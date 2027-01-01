import Foundation
import llama

/// Tokens that are processed together
final class Batch {
    private let batch: OpaquePointer

    init(context: Context) throws {
        guard let batch = llama_batch_ext_init(context) else {
            throw SwiftLlamaError.others("Cannot create a batch")
        }
        self.batch = batch
    }

    deinit {
        llama_batch_ext_free(batch)
    }

    func clear() {
        llama_batch_ext_clear(batch)
    }

    func add(token: Token, position: Position, logits: Bool) throws {
        let index = llama_batch_ext_add_token(batch, 0, token)
        var position = position

        guard index >= 0,
              llama_batch_ext_set_pos(batch, index, &position),
              llama_batch_ext_set_output_logits(batch, index, logits) else {
            throw SwiftLlamaError.decodeError
        }
    }

    func decode(in context: Context) throws {
        guard llama_process(context, LLAMA_PROCESS_TYPE_DECODE, batch) == 0 else {
            throw SwiftLlamaError.decodeError
        }
    }
}
