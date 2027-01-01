import Foundation

struct ChatConfiguration: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var titleSource: ChatTitleSource?
    var modelName: String
    var modelFileID: UUID?
    var settings = ChatSettings()
    var messages: [ChatMessage] = []
    var documents: [RAGDocument] = []
    var createdAt = Date()
    var updatedAt = Date()
    var modelFileURL: URL?
    /// The vision file of the model, only set while a reply is written
    var projectorFileURL: URL?
    
    static var sample: ChatConfiguration {
        ChatConfiguration(title: sampleTitle, titleSource: .placeholder, modelName: "No model selected")
    }
}
