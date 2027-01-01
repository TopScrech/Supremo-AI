import Foundation

/// Everything attached to the message being written
struct DraftAttachments: Equatable {
    static let maximumImageCount = 4
    
    var images: [DraftImage] = []
    var documents: [RAGDocument] = []
    
    init() {}
    
    /// Brings the attachments of a sent message back for editing
    init(_ attachments: MessageAttachments) {
        images = attachments.imageNames.compactMap { name in
            (try? Data(contentsOf: ChatImageStore.url(for: name))).map { DraftImage(id: name, data: $0) }
        }
        documents = attachments.documents
    }
    
    var isEmpty: Bool {
        images.isEmpty && documents.isEmpty
    }
    
    var remainingImageCount: Int {
        max(0, Self.maximumImageCount - images.count)
    }
}
