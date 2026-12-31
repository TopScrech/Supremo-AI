import Foundation

/// Sends each chat to the engine that runs its model
struct AppInferenceEngine: LocalInferenceEngine {
    private let swiftLlama = SwiftLlamaInferenceEngine()
    private let apple = AppleInferenceEngine()
    
    var isAvailable: Bool {
        swiftLlama.isAvailable
    }
    
    func prepare(chat: ChatConfiguration, onLoadProgress: @escaping @Sendable (Double) -> Void) async throws {
        try await engine(for: chat).prepare(chat: chat, onLoadProgress: onLoadProgress)
    }
    
    func eject(chat: ChatConfiguration) async {
        await engine(for: chat).eject(chat: chat)
    }
    
    func response(for prompt: String, chat: ChatConfiguration, context: [RAGDocument]) async throws -> String {
        try await engine(for: chat).response(for: prompt, chat: chat, context: context)
    }
    
    func responseStream(for prompt: String, chat: ChatConfiguration, context: [RAGDocument], searchMaps: MapSearchHandler?) async throws -> AsyncThrowingStream<String, Error> {
        try await engine(for: chat).responseStream(for: prompt, chat: chat, context: context, searchMaps: searchMaps)
    }
    
    func title(for message: String, chat: ChatConfiguration) async throws -> String? {
        try await engine(for: chat).title(for: message, chat: chat)
    }
    
    private func engine(for chat: ChatConfiguration) -> LocalInferenceEngine {
        chat.appleModel == nil ? swiftLlama : apple
    }
}
