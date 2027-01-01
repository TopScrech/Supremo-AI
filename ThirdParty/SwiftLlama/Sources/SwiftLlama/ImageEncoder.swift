import Foundation
import llama

/// Turns images into tokens with the vision file that belongs to a model
final class ImageEncoder {
    let path: String
    private let context: OpaquePointer

    init(path: String, model: Model, configuration: Configuration) throws {
        var params = mtmd_context_params_default()
        // Reading an image takes minutes on the CPU of a phone, even when the model itself runs there
        #if targetEnvironment(simulator)
            params.use_gpu = false
        #else
            params.use_gpu = true
        #endif
        params.n_threads = Int32(configuration.contextParameters.n_threads)
        params.print_timings = false
        params.warmup = false
        // Models with a dynamic resolution could otherwise fill the whole context with one image
        params.image_max_tokens = Int32(max(256, min(1024, configuration.nCTX / 8)))

        guard let context = mtmd_init_from_file(path, model, params) else {
            throw SwiftLlamaError.others("Cannot load the image support of this model")
        }

        guard mtmd_support_vision(context) else {
            mtmd_free(context)
            throw SwiftLlamaError.others("This model doesn't support images")
        }

        self.path = path
        self.context = context
    }

    deinit {
        mtmd_free(context)
    }

    /// Returns the next position and the number of tokens taken from the context
    func decode(_ prompt: String, imagePaths: [String], context llamaContext: Context, batchSize: Int) throws -> (position: Int32, tokenCount: Int) {
        var bitmaps: [OpaquePointer?] = []
        defer {
            bitmaps.forEach { mtmd_bitmap_free($0) }
        }

        for imagePath in imagePaths {
            let result = mtmd_helper_bitmap_init_from_file(context, imagePath, false, mtmd_helper_init_opt_default())
            guard let bitmap = result.bitmap else { throw SwiftLlamaError.imageError }
            bitmaps.append(bitmap)
        }

        guard let chunks = mtmd_input_chunks_init() else { throw SwiftLlamaError.imageError }
        defer {
            mtmd_input_chunks_free(chunks)
        }

        let status = prompt.withCString { text in
            var input = mtmd_input_text(text: text, text_len: strlen(text), add_special: true, parse_special: true)
            return mtmd_tokenize(context, chunks, &input, &bitmaps, bitmaps.count)
        }
        guard status == 0 else { throw SwiftLlamaError.imageError }

        let tokenCount = mtmd_helper_get_n_tokens(chunks)
        let contextLength = Int(llama_n_ctx(llamaContext))
        guard tokenCount < contextLength else {
            throw SwiftLlamaError.contextExceeded(tokens: tokenCount, contextLength: contextLength)
        }

        var position: Int32 = 0
        let chunkCount = mtmd_input_chunks_size(chunks)

        // One by one, so a stopped reply doesn't wait for every image
        for index in 0..<chunkCount {
            try Task.checkCancellation()

            guard mtmd_helper_eval_chunk_single(context, llamaContext, mtmd_input_chunks_get(chunks, index), position, 0, Int32(batchSize), index == chunkCount - 1, &position) == 0 else {
                throw SwiftLlamaError.decodeError
            }
        }

        return (position, tokenCount)
    }
}
