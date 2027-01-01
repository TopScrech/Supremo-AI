import Foundation

struct ModelFile: Identifiable, Codable, Equatable {
    var id = UUID()
    var displayName: String
    var fileName: String
    var localURL: URL?
    var remoteURL: URL?
    var quantization: String
    var family: InferenceKind
    var promptTemplate: String? = nil
    var ggufPromptTemplate: String? = nil
    var isMultimodalProjector = false
    var isPartialDownload: Bool?
    
    var isAvailableLocally: Bool { localURL != nil && isPartialDownload != true }
    var isRunnableChatModel: Bool { appleModel?.isAvailable ?? (isAvailableLocally && !isMultimodalProjector) }
    
    private var completeFileName: String {
        let downloadFileSuffix = ".download"
        return fileName.hasSuffix(downloadFileSuffix) ? String(fileName.dropLast(downloadFileSuffix.count)) : fileName
    }
    
    var isReasoning: Bool {
        if let catalogModel = ModelCatalog.model(for: completeFileName) {
            return catalogModel.isReasoning
        }
        
        // Imported models are recognized by their name or chat template
        let nameMarkers = ["reasoning", "thinking", "deepseek-r1"]
        let templateMarkers = ["<think>", "<|think|>", "enable_thinking", "reasoning_effort"]
        
        return nameMarkers.contains { completeFileName.localizedStandardContains($0) } ||
        templateMarkers.contains { ggufPromptTemplate?.contains($0) == true }
    }
    
    var supportsTools: Bool {
        if appleModel != nil { return true }
        
        if let catalogModel = ModelCatalog.model(for: completeFileName) {
            return catalogModel.supportsTools
        }
        
        // Imported models need a chat template that both lists the available tools and formats tool calls
        guard let ggufPromptTemplate, ggufPromptTemplate.contains("tool_calls") else { return false }
        return ggufPromptTemplate.contains(#/\btools\b/#.wordBoundaryKind(.simple))
    }
    
    /// Imported models are recognized once their vision file is there too, see `ChatAppModel.projector(for:)`
    var supportsImages: Bool {
        appleModel?.supportsImages ?? (ModelCatalog.model(for: completeFileName)?.supportsImages == true)
    }
    
    /// Whether an imported vision file belongs to this model, such as `mmproj-Name-F16` to `Name-Q4_K_M`
    func matchesProjector(_ projector: ModelFile) -> Bool {
        let name = projector.fileName.lowercased()
            .replacing(#/\.gguf$/#, with: "")
            .replacing(#/[-_.]?mmproj[-_.]?/#, with: "")
            .replacing(#/[-_.]?(bf16|f16|f32|q\d\w*)$/#, with: "")
        
        return name.count > 5 && fileName.lowercased().hasPrefix(name)
    }
    
    static func isMultimodalProjectorFileName(_ fileName: String) -> Bool {
        fileName.localizedStandardContains("mmproj")
    }
}
