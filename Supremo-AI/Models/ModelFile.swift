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
    var isRunnableChatModel: Bool { isAvailableLocally && !isMultimodalProjector }
    
    var isReasoning: Bool {
        let downloadFileSuffix = ".download"
        let completeFileName = fileName.hasSuffix(downloadFileSuffix) ? String(fileName.dropLast(downloadFileSuffix.count)) : fileName
        
        if let catalogModel = ModelCatalog.model(for: completeFileName) {
            return catalogModel.isReasoning
        }
        
        // Imported models are recognized by their name or chat template
        let nameMarkers = ["reasoning", "thinking", "deepseek-r1"]
        let templateMarkers = ["<think>", "<|think|>", "enable_thinking", "reasoning_effort"]
        
        return nameMarkers.contains { completeFileName.localizedStandardContains($0) } ||
        templateMarkers.contains { ggufPromptTemplate?.contains($0) == true }
    }
    
    static func isMultimodalProjectorFileName(_ fileName: String) -> Bool {
        fileName.localizedStandardContains("mmproj")
    }
}
