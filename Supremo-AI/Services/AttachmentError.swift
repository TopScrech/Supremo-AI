import Foundation

enum AttachmentError: LocalizedError {
    case unreadableImage, unreadableDocument, emptyDocument
    
    var errorDescription: String? {
        switch self {
        case .unreadableImage: "This image couldn't be opened"
        case .unreadableDocument: "This file couldn't be read as text"
        case .emptyDocument: "This file has no text. Scanned pages can be attached as images instead"
        }
    }
}
