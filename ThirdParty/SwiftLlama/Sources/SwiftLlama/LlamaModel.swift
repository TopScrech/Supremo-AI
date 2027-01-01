import Foundation
import llama

class LlamaModel {
    private let model: Model
    private let vocab: OpaquePointer
    private var configuration: Configuration
    private let context: OpaquePointer
    private var sampler: UnsafeMutablePointer<llama_sampler>
    private var batch: Batch?
    private var tokens: [Token]
    private var currentTokenPosition: Int32 = 0
    /// Images can take more tokens than positions, so both are counted
    private var usedTokenCount = 0
    private var imageEncoder: ImageEncoder?
    private var generatedTokenCount: Int32 = 0
    private var ended = false

    var shouldContinue: Bool {
        generatedTokenCount < configuration.maxTokenCount && !ended
    }

    init(path: String, configuration: Configuration = .init(), onLoadProgress: (@Sendable (Double) -> Void)? = nil) throws {
        self.configuration = configuration
        llama_backend_init()
        llama_numa_init(GGML_NUMA_STRATEGY_DISABLED)

        var model_params = llama_model_default_params()
        if !configuration.useMetal {
            model_params.n_gpu_layers = 0
        }
        #if targetEnvironment(simulator)
            model_params.n_gpu_layers = 0
        #endif

        let progressReporter = onLoadProgress.map { LoadProgressReporter($0) }
        if let progressReporter {
            model_params.progress_callback_user_data = Unmanaged.passUnretained(progressReporter).toOpaque()
            model_params.progress_callback = { progress, userData in
                if let userData {
                    Unmanaged<LoadProgressReporter>.fromOpaque(userData).takeUnretainedValue().report(progress)
                }
                return true
            }
        }

        let loadedModel = withExtendedLifetime(progressReporter) {
            llama_model_load_from_file(path, model_params)
        }
        guard let model = loadedModel else {
            throw SwiftLlamaError.others("Cannot load model at path \(path)")
        }
        self.model = model
        guard let vocab = llama_model_get_vocab(model) else {
            throw SwiftLlamaError.others("Cannot load model vocabulary")
        }
        self.vocab = vocab

        guard let context = llama_init_from_model(model, configuration.contextParameters) else {
            throw SwiftLlamaError.others("Cannot load model context")
        }
        self.context = context

        self.tokens = []
        self.batch = try Batch(context: context)

        self.sampler = Self.makeSampler(for: configuration)

        try checkContextLength(context: context, model: model)
    }

    /// Applies everything that doesn't need a reload, see `Configuration.requiresReload(for:)`
    func update(_ configuration: Configuration) {
        self.configuration = configuration
        llama_sampler_free(sampler)
        sampler = Self.makeSampler(for: configuration)
    }

    private static func makeSampler(for configuration: Configuration) -> UnsafeMutablePointer<llama_sampler> {
        let sampler = llama_sampler_chain_init(llama_sampler_chain_default_params())!
        llama_sampler_chain_add(sampler, llama_sampler_init_top_k(Int32(configuration.topK)))
        llama_sampler_chain_add(sampler, llama_sampler_init_top_p(configuration.topP, 1))
        llama_sampler_chain_add(sampler, llama_sampler_init_temp(configuration.temperature))
        llama_sampler_chain_add(sampler, llama_sampler_init_dist(UInt32(configuration.seed)))
        return sampler
    }

    private func checkContextLength(context: Context, model: Model) throws {
        let n_ctx = llama_n_ctx(context)
        let n_ctx_train = llama_model_n_ctx_train(model)
        if n_ctx > n_ctx_train {
            throw SwiftLlamaError.others("Model was trained on \(n_ctx_train) context but tokens \(n_ctx) specified")
        }
    }

    func start(for prompt: Prompt) throws {
        clear()
        llama_sampler_reset(sampler)
        
        if !prompt.imagePaths.isEmpty {
            try decodeImagePrompt(prompt)
            return
        }
        
        print("SwiftLlama Gemma4: tokenizing prompt characters=\(prompt.prompt.count)")
        tokens = tokenize(text: prompt.prompt, addBos: true)
        print("SwiftLlama Gemma4: tokenized prompt tokens=\(tokens.count)")
        guard !tokens.isEmpty else {
            throw SwiftLlamaError.others("Prompt tokenization returned no tokens")
        }
        let contextLength = Int(llama_n_ctx(context))
        guard tokens.count < contextLength else {
            throw SwiftLlamaError.contextExceeded(tokens: tokens.count, contextLength: contextLength)
        }

        print("SwiftLlama Gemma4: starting prompt decode tokens=\(tokens.count) batchSize=\(configuration.batchSize)")
        try decodePromptChunks()
        print("SwiftLlama Gemma4: finished prompt decode")
        currentTokenPosition = Int32(tokens.count)
        usedTokenCount = tokens.count
    }

    private func decodeImagePrompt(_ prompt: Prompt) throws {
        guard let projectorPath = prompt.projectorPath else { throw SwiftLlamaError.imageError }

        if imageEncoder?.path != projectorPath {
            // Freed first so two are never held in memory at once
            imageEncoder = nil
            imageEncoder = try ImageEncoder(path: projectorPath, model: model, configuration: configuration)
        }

        guard let imageEncoder else { throw SwiftLlamaError.imageError }
        let result = try imageEncoder.decode(prompt.prompt, imagePaths: prompt.imagePaths, context: context, batchSize: configuration.batchSize)
        currentTokenPosition = result.position
        usedTokenCount = result.tokenCount
    }

    private func decodePromptChunks() throws {
        guard let batch else { return }

        for chunkStart in stride(from: 0, to: tokens.count, by: configuration.batchSize) {
            let chunkEnd = min(chunkStart + configuration.batchSize, tokens.count)
            let isLastChunk = chunkEnd == tokens.count

            batch.clear()
            for index in chunkStart..<chunkEnd {
                try batch.add(token: tokens[index], position: Int32(index), logits: isLastChunk && index == chunkEnd - 1)
            }

            print("SwiftLlama Gemma4: decoding prompt chunk tokens=\(chunkEnd - chunkStart)")
            try batch.decode(in: context)
        }
    }

    func `continue`() throws -> String {
        guard let batch else { return "" }

        if generatedTokenCount == 0 {
            print("SwiftLlama Gemma4: sampling first response token")
        }
        let newToken = llama_sampler_sample(sampler, context, -1)

        if llama_vocab_is_eog(vocab, newToken) || usedTokenCount >= Int(llama_n_ctx(context)) {
            ended = true
            return ""
        }

        let piece = tokenToString(token: newToken)

        batch.clear()
        try batch.add(token: newToken, position: currentTokenPosition, logits: true)
        currentTokenPosition += 1
        usedTokenCount += 1
        generatedTokenCount += 1

        if generatedTokenCount == 1 {
            print("SwiftLlama Gemma4: decoding first response token")
        }
        try batch.decode(in: context)
        if generatedTokenCount == 1 {
            print("SwiftLlama Gemma4: decoded first response token")
        }
        return piece
    }

    // MARK: - Helpers

    private static let visibleSpecialTokens: Set<String> = [
        "<|channel>", "<channel|>",
        "<tool_call>", "</tool_call>",
        "<|tool_call>", "<tool_call|>", "<|\"|>",
        "<|tool_call_start|>", "<|tool_call_end|>",
        "[TOOL_CALLS]", "[ARGS]", "<|python_tag|>"
    ]

    /// Convert a sampled token to a Swift String (valid UTF-8, no interleaved \0 bytes).
    private func tokenToString(token: llama_token) -> String {
        let text = tokenToString(token: token, special: false)
        guard text.isEmpty else { return text }

        // Special tokens are hidden, except those separating Gemma's reasoning from its answer and those of tool calls
        let specialText = tokenToString(token: token, special: true)
        return Self.visibleSpecialTokens.contains(specialText) ? specialText : ""
    }

    private func tokenToString(token: llama_token, special: Bool) -> String {
        var cap: Int32 = 32
        var buf = [CChar](repeating: 0, count: Int(cap))

        // First attempt
        var written = buf.withUnsafeMutableBufferPointer { p -> Int32 in
            guard let base = p.baseAddress else { return 0 }
            // Use the signature your llama module exposes (this matches your previous use: 6 args)
            return llama_token_to_piece(vocab, token, base, cap, 0, special)
        }

        // If negative, allocate required size and retry
        if written < 0 {
            cap = -written
            buf = [CChar](repeating: 0, count: Int(cap))
            written = buf.withUnsafeMutableBufferPointer { p -> Int32 in
                guard let base = p.baseAddress else { return 0 }
                return llama_token_to_piece(vocab, token, base, cap, 0, special)
            }
        }

        let count = Int(max(0, written))
        if count == 0 { return "" }

        // Decode exact byte count (no trailing NUL included)
        let bytes: [UInt8] = buf.prefix(count).map { UInt8(bitPattern: $0) }
        return String(decoding: bytes, as: UTF8.self)
    }

    private func tokenize(text: String, addBos: Bool) -> [Token] {
        let utf8Count = text.utf8.count
        let n_tokens = utf8Count + (addBos ? 1 : 0) + 1

        return Array(unsafeUninitializedCapacity: n_tokens) { buffer, initializedCount in
            let tokenCount = Int(
                llama_tokenize(vocab, text, Int32(utf8Count), buffer.baseAddress, Int32(n_tokens), addBos, true)
            )
            initializedCount = max(0, min(tokenCount, n_tokens))
        }
    }

    func clear() {
        ended = false
        currentTokenPosition = 0
        usedTokenCount = 0
        generatedTokenCount = 0
        tokens.removeAll()
        llama_memory_clear(llama_get_memory(context), true)
    }

    deinit {
        // These use the model and its context, so they have to go first
        imageEncoder = nil
        batch = nil
        llama_sampler_free(sampler)
        llama_free(context)
        llama_model_free(model)
    }
}
