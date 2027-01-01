import Foundation

extension ChatMessage {
    var attachments: MessageAttachments {
        MessageAttachments(imageNames: imageNames ?? [], documents: documents ?? [])
    }
    
    /// Saved images that still exist
    var imageURLs: [URL] {
        (imageNames ?? [])
            .map(ChatImageStore.url)
            .filter { FileManager.default.fileExists(atPath: $0.path(percentEncoded: false)) }
    }
    
    /// A user's message the way models get it, with its documents
    func modelText(includesTools: Bool) -> String {
        let text = ChatTool.modelText(for: text, includesTools: includesTools).trimmingCharacters(in: .whitespacesAndNewlines)
        return (documents ?? []).addingContext(to: text)
    }
}
