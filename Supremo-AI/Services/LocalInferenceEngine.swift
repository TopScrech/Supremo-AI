import Foundation
import SwiftLlama
import OSLog

protocol LocalInferenceEngine {
    var isAvailable: Bool { get }
    func prepare(chat: ChatConfiguration, onLoadProgress: @escaping @Sendable (Double) -> Void) async throws
    func eject(chat: ChatConfiguration) async
    func response(for prompt: String, chat: ChatConfiguration, context: [RAGDocument]) async throws -> String
    /// Engines with native tools call `searchMaps` while writing, others ask for a search in their reply
    func responseStream(for prompt: String, chat: ChatConfiguration, context: [RAGDocument], searchMaps: MapSearchHandler?) async throws -> AsyncThrowingStream<String, Error>
    func title(for message: String, chat: ChatConfiguration) async throws -> String?
}

enum InferenceEngineError: LocalizedError {
    case backendUnavailable
    
    var errorDescription: String? {
        switch self {
        case .backendUnavailable:
            "The native inference backend could not load the selected model"
        }
    }
}

struct SwiftLlamaInferenceEngine: LocalInferenceEngine {
    let isAvailable = true
    /// Reasoning counts as output, without extra room it could leave none for the answer
    private static let thinkingTokenAllowance = 2048
    /// Every image is read again for each reply, and takes up to an eighth of the context
    private static let maximumImageCount = 4
    private static let swiftLlamaStore = SwiftLlamaModelStore()
    private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "AI-Chats", category: "LocalInferenceEngine")
    
    func prepare(chat: ChatConfiguration, onLoadProgress: @escaping @Sendable (Double) -> Void) async throws {
        guard let modelURL = chat.modelFileURL else {
            throw InferenceEngineError.backendUnavailable
        }
        
        try await Self.swiftLlamaStore.prepare(
            modelPath: modelURL.path(),
            configuration: swiftLlamaConfiguration(for: chat),
            onLoadProgress: onLoadProgress
        )
    }
    
    func eject(chat: ChatConfiguration) async {
        guard let modelURL = chat.modelFileURL else { return }
        
        await Self.swiftLlamaStore.eject(modelPath: modelURL.path())
    }
    
    func response(for prompt: String, chat: ChatConfiguration, context: [RAGDocument]) async throws -> String {
        guard let modelURL = chat.modelFileURL else {
            throw InferenceEngineError.backendUnavailable
        }
        
        let messages = [PromptMessage(text: promptWithRAG(prompt: prompt, context: context))]
        return try await swiftLlamaResponse(for: messages, chat: chat, modelURL: modelURL)
    }
    
    func responseStream(for prompt: String, chat: ChatConfiguration, context: [RAGDocument], searchMaps: MapSearchHandler?) async throws -> AsyncThrowingStream<String, Error> {
        guard let modelURL = chat.modelFileURL else {
            throw InferenceEngineError.backendUnavailable
        }
        
        let messages = conversation(endingWith: prompt, chat: chat, context: context)
        
        return try await swiftLlamaResponseStream(for: messages, chat: chat, modelURL: modelURL)
    }
    
    func title(for message: String, chat: ChatConfiguration) async throws -> String? {
        guard let modelURL = chat.modelFileURL else {
            throw InferenceEngineError.backendUnavailable
        }
        
        // Only settings that don't reload the model are changed
        var titleChat = chat
        titleChat.settings.isThinkingEnabled = false
        titleChat.settings.prompt.systemPrompt = ChatTitleFormatter.instructions
        titleChat.settings.sampling.temperature = 0.3
        titleChat.settings.prediction.maxOutputTokens = 32
        
        let messages = [PromptMessage(text: ChatTitleFormatter.prompt(for: message))]
        let response = try await Self.swiftLlamaStore.response(
            modelPath: modelURL.path(),
            configuration: swiftLlamaConfiguration(for: titleChat),
            prompt: formattedSwiftLlamaPrompt(messages, chat: titleChat) + finishedReasoning(for: titleChat)
        )
        
        return ChatTitleFormatter.cleaned(cleanedSwiftLlamaOutput(response))
    }
    
    /// Starts a reply after its reasoning, for models that would otherwise reason about a title first
    private func finishedReasoning(for chat: ChatConfiguration) -> String {
        let format = chat.settings.prompt.promptFormat
        
        if chat.settings.inference == .gptOSS || format.contains("<|start|>") {
            return "<|channel|>final<|message|>"
        }
        
        return format.contains("</think>") || chat.settings.inference == .deepseek ? "<think>\n\n</think>\n\n" : ""
    }
    
    private func swiftLlamaResponse(for messages: [PromptMessage], chat: ChatConfiguration, modelURL: URL) async throws -> String {
        let configuration = swiftLlamaConfiguration(for: chat)
        let formattedPrompt = formattedSwiftLlamaPrompt(messages, chat: chat)
        logger.info("Starting SwiftLlama response. promptCharacters=\(formattedPrompt.count) batchSize=\(configuration.batchSize) context=\(configuration.nCTX) maxTokens=\(configuration.maxTokenCount)")
        let rawOutput = try await Self.swiftLlamaStore.response(
            modelPath: modelURL.path(),
            configuration: configuration,
            prompt: formattedPrompt
        )
        logger.info("Finished SwiftLlama response. outputCharacters=\(rawOutput.count)")
        return cleanedSwiftLlamaOutput(rawOutput)
    }
    
    private func swiftLlamaResponseStream(for messages: [PromptMessage], chat: ChatConfiguration, modelURL: URL) async throws -> AsyncThrowingStream<String, Error> {
        let configuration = swiftLlamaConfiguration(for: chat)
        let formattedPrompt = formattedSwiftLlamaPrompt(messages, chat: chat)
        logger.info("Starting SwiftLlama response stream. promptCharacters=\(formattedPrompt.count) batchSize=\(configuration.batchSize) context=\(configuration.nCTX) maxTokens=\(configuration.maxTokenCount)")
        let rawStream = try await Self.swiftLlamaStore.responseStream(
            modelPath: modelURL.path(),
            configuration: configuration,
            prompt: formattedPrompt,
            imageURLs: messages.flatMap(\.imageURLs),
            projectorURL: chat.projectorFileURL
        )
        
        return AsyncThrowingStream { continuation in
            let task = Task {
                var rawOutput = ""
                
                do {
                    for try await delta in rawStream {
                        try Task.checkCancellation()
                        rawOutput += delta
                        continuation.yield(cleanedSwiftLlamaOutput(rawOutput))
                    }
                    
                    logger.info("Finished SwiftLlama response stream. outputCharacters=\(rawOutput.count)")
                    continuation.finish()
                } catch is CancellationError {
                    logger.info("Cancelled SwiftLlama response stream. outputCharacters=\(rawOutput.count)")
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            
            continuation.onTermination = { @Sendable _ in
                task.cancel()
            }
        }
    }
    
    private func swiftLlamaConfiguration(for chat: ChatConfiguration) -> Configuration {
        Configuration(
            seed: 1234,
            topK: chat.settings.sampling.topK,
            topP: Float(chat.settings.sampling.topP),
            nCTX: chat.settings.prediction.contextLength,
            temperature: Float(chat.settings.sampling.temperature),
            batchSize: chat.settings.prediction.batchSize,
            useMetal: chat.settings.prediction.useMetal,
            maxTokenCount: chat.settings.prediction.maxOutputTokens + (isThinking(in: chat) ? Self.thinkingTokenAllowance : 0),
            stopTokens: swiftLlamaStopTokens(for: chat)
        )
    }
    
    private func formattedSwiftLlamaPrompt(_ messages: [PromptMessage], chat: ChatConfiguration) -> String {
        let systemPrompt = chat.settings.prompt.systemPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        
        if chat.settings.modelSettingsTemplate == ChatSettingsTemplate.ggufTemplateName,
           let formattedPrompt = ChatTemplateFormatter.format(template: chat.settings.prompt.promptFormat, messages: templateMessages(messages, systemPrompt: systemPrompt)) {
            return formattedPrompt
        }
        
        // Gemma 4 looks for this token on the first line of its system turn
        let instructions = isThinking(in: chat) ? "<|think|>\n\(systemPrompt)" : systemPrompt
        return PromptFormatter.format(promptFormat(for: chat), systemPrompt: instructions, messages: messages)
    }
    
    private func templateMessages(_ messages: [PromptMessage], systemPrompt: String) -> [ChatTemplateMessage] {
        let turns = messages.map { ChatTemplateMessage(role: $0.isReply ? "assistant" : "user", content: $0.text) }
        return systemPrompt.isEmpty ? turns : [ChatTemplateMessage(role: "system", content: systemPrompt)] + turns
    }
    
    private func isThinking(in chat: ChatConfiguration) -> Bool {
        chat.settings.isThinkingEnabled && chat.settings.supportsThinkingSwitch
    }
    
    private func promptFormat(for chat: ChatConfiguration) -> String {
        // Images have their own marker
        let format = chat.settings.prompt.promptFormat.replacing("<image>\n", with: "")
        
        // The empty thought turns thinking off for larger Gemma 4 models, but makes E2B and E4B write their reasoning as the answer
        let isSmallModel = ["E2B", "E4B"].contains(where: chat.modelName.localizedCaseInsensitiveContains)
        guard isThinking(in: chat) || isSmallModel else { return format }
        return format.replacing(PromptFormatter.emptyThought, with: "")
    }
    
    private func swiftLlamaStopTokens(for chat: ChatConfiguration) -> [String] {
        let customStopTokens = chat.settings.prompt.reversePrompt
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        
        var stopTokens: [String] = []
        for token in customStopTokens + ["<turn|>", "<|turn>user", "<|turn>system", "<｜end▁of▁sentence｜>", "<｜User｜>"] where !stopTokens.contains(token) {
            stopTokens.append(token)
        }
        return stopTokens
    }
    
    private func cleanedSwiftLlamaOutput(_ output: String) -> String {
        output
            .replacing("<turn|>", with: "")
            .replacing("<｜end▁of▁sentence｜>", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    private func promptWithRAG(prompt: String, context: [RAGDocument]) -> String {
        context.addingContext(to: prompt)
    }
    
    /// The conversation so far, ending with the prompt or the map results that need a reply
    private func conversation(endingWith prompt: String, chat: ChatConfiguration, context: [RAGDocument]) -> [PromptMessage] {
        let lastPromptIndex = chat.messages.lastIndex { $0.role == .user }
        let start = chat.settings.includesChatHistory ? chat.messages.startIndex : lastPromptIndex ?? chat.messages.endIndex
        
        let imageMessageIDs = imageMessageIDs(in: chat.messages[start...], chat: chat)
        
        let history = chat.messages.indices[start...].flatMap { index in
            promptMessages(for: chat.messages[index], includesImages: imageMessageIDs.contains(chat.messages[index].id), context: index == lastPromptIndex ? context : [], includesMaps: chat.settings.isMapsEnabled, lastMessageID: chat.messages.last?.id)
        }
        let messages = PromptMessage.alternating(history)
        
        guard let last = messages.last, !last.isReply else {
            return [PromptMessage(text: promptWithRAG(prompt: prompt, context: context))]
        }
        
        return messages
    }
    
    /// The latest messages whose images are sent
    private func imageMessageIDs(in messages: ArraySlice<ChatMessage>, chat: ChatConfiguration) -> Set<UUID> {
        guard chat.projectorFileURL != nil else { return [] }
        var ids = Set<UUID>()
        var count = 0
        
        for message in messages.reversed() where message.imageNames?.isEmpty == false {
            count += message.imageURLs.count
            guard ids.isEmpty || count <= Self.maximumImageCount else { break }
            ids.insert(message.id)
        }
        
        return ids
    }
    
    private func userMessage(_ message: ChatMessage, includesImages: Bool, context: [RAGDocument], includesMaps: Bool) -> PromptMessage? {
        // Text with a marker would be taken for another image
        let text = message.modelText(includesTools: includesMaps).replacing(ImageMarker.text, with: "")
        let imageURLs = includesImages ? message.imageURLs : []
        var parts = imageURLs.map { _ in ImageMarker.text }
        
        if imageURLs.isEmpty, message.imageNames?.isEmpty == false {
            parts.append("[The user attached an image here that you can't see]")
        }
        
        if !text.isEmpty {
            parts.append(text)
        }
        
        guard !parts.isEmpty else { return nil }
        return PromptMessage(text: promptWithRAG(prompt: parts.joined(separator: "\n"), context: context), imageURLs: imageURLs)
    }
    
    private func promptMessages(for message: ChatMessage, includesImages: Bool, context: [RAGDocument], includesMaps: Bool, lastMessageID: UUID?) -> [PromptMessage] {
        switch message.role {
        case .user:
            return userMessage(message, includesImages: includesImages, context: context, includesMaps: includesMaps).map { [$0] } ?? []
            
        case .assistant:
            let searches = includesMaps ? message.mapSearches ?? [] : []
            // The reply to a new search hasn't been written yet
            let isNew = message.id == lastMessageID && message.text.isEmpty
            let turns = searches.flatMap {
                [PromptMessage(isReply: true, text: MapTool.callText(for: $0.request)), PromptMessage(text: MapTool.responseText(for: $0, isNew: isNew))]
            }
            
            // Models expect earlier replies without their reasoning
            let answer = AssistantReply(message.targetText ?? message.text).answer.replacing(ImageMarker.text, with: "").trimmingCharacters(in: .whitespacesAndNewlines)
            return answer.isEmpty ? turns : turns + [PromptMessage(isReply: true, text: answer)]
            
        case .system, .rag:
            return []
        }
    }
}
