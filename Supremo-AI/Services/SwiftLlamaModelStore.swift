import Foundation
import SwiftLlama

actor SwiftLlamaModelStore {
    private var modelPath = ""
    private var configuration: Configuration?
    private var swiftLlama: SwiftLlama?
    
    func prepare(modelPath: String, configuration: Configuration, onLoadProgress: @escaping @Sendable (Double) -> Void) async throws {
        _ = try await swiftLlama(modelPath: modelPath, configuration: configuration, onLoadProgress: onLoadProgress)
    }
    
    func response(modelPath: String, configuration: Configuration, prompt: String) async throws -> String {
        let swiftLlama = try await swiftLlama(modelPath: modelPath, configuration: configuration)
        return try await swiftLlama.start(rawPrompt: prompt)
    }
    
    func responseStream(modelPath: String, configuration: Configuration, prompt: String, imageURLs: [URL] = [], projectorURL: URL? = nil) async throws -> AsyncThrowingStream<String, Error> {
        let swiftLlama = try await swiftLlama(modelPath: modelPath, configuration: configuration)
        return await swiftLlama.start(for: Prompt(
            type: .raw,
            userMessage: prompt,
            imagePaths: imageURLs.map { $0.path(percentEncoded: false) },
            projectorPath: projectorURL?.path(percentEncoded: false)
        ))
    }
    
    func eject(modelPath: String) {
        guard self.modelPath == modelPath else { return }
        
        unload()
    }
    
    private func unload() {
        swiftLlama = nil
        configuration = nil
        modelPath = ""
    }
    
    private func swiftLlama(
        modelPath: String,
        configuration: Configuration,
        onLoadProgress: (@Sendable (Double) -> Void)? = nil
    ) async throws -> SwiftLlama {
        if self.modelPath == modelPath, let swiftLlama, self.configuration?.requiresReload(for: configuration) == false {
            self.configuration = configuration
            await swiftLlama.update(configuration)
            return swiftLlama
        }
        
        // Freed first so two models are never held in memory at once
        unload()
        
        let swiftLlama = try SwiftLlama(modelPath: modelPath, modelConfiguration: configuration, onLoadProgress: onLoadProgress)
        self.modelPath = modelPath
        self.configuration = configuration
        self.swiftLlama = swiftLlama
        return swiftLlama
    }
}
