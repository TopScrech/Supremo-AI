import Foundation
import llama

public struct Configuration {
    static let historySize = 5
    public let seed: Int
    public let topK: Int
    public let topP: Float
    public let nCTX: Int
    public let temperature: Float
    public let maxTokenCount: Int
    public let batchSize: Int
    public let useMetal: Bool
    public let stopTokens: [String]

    public init(seed: Int = 1234,
                topK: Int = 40,
                topP: Float = 0.9,
                nCTX: Int = 2048,
                temperature: Float = 0.2,
                batchSize: Int = 2048,
                useMetal: Bool = true,
                stopSequence: String? = nil,
                maxTokenCount: Int = 1024,
                stopTokens: [String] = []) {
        self.seed = seed
        self.topK = topK
        self.topP = topP
        self.nCTX = nCTX
        self.batchSize = batchSize
        #if targetEnvironment(simulator)
            self.useMetal = false
        #else
            self.useMetal = useMetal
        #endif
        self.temperature = temperature
        self.maxTokenCount = maxTokenCount
        self.stopTokens = stopTokens
    }

    /// Whether switching to another configuration needs the model and its context to be loaded again
    public func requiresReload(for other: Configuration) -> Bool {
        nCTX != other.nCTX || batchSize != other.batchSize || useMetal != other.useMetal
    }
}

extension Configuration {
    var contextParameters: ContextParameters {
        var params = llama_context_default_params()
        let processorCount = max(1, min(16, ProcessInfo.processInfo.processorCount - 2))
        params.n_ctx = max(8, UInt32(self.nCTX)) // minimum context size is 8
        params.n_batch = UInt32(batchSize)
        params.n_ubatch = min(UInt32(batchSize), 512)
        params.n_threads = Int32(processorCount)
        params.n_threads_batch = Int32(processorCount)
        if !useMetal {
            params.flash_attn_type = LLAMA_FLASH_ATTN_TYPE_DISABLED
            params.offload_kqv = false
            params.op_offload = false
        }
        return params
    }
}
