/// The attachments of a sent message, with its images already saved
nonisolated struct MessageAttachments: Equatable {
    var imageNames: [String] = []
    var documents: [RAGDocument] = []
    
    var isEmpty: Bool {
        imageNames.isEmpty && documents.isEmpty
    }
}
