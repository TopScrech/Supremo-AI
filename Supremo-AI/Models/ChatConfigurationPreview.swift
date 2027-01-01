extension ChatConfiguration {
    /// The latest message for the chat list, skipping replies that have no answer yet
    var lastMessagePreview: String? {
        for message in messages.reversed() {
            let preview: String
            
            switch message.role {
            case .user:
                let text = message.text.prefix(300).split(whereSeparator: \.isWhitespace).joined(separator: " ")
                preview = "You: " + (text.isEmpty ? message.attachments.imageNames.isEmpty ? "File" : "Image" : text)
            case .assistant:
                preview = MarkdownPreview.text(from: AssistantReply(message.text).answer)
            case .system, .rag:
                continue
            }
            
            if !preview.isEmpty {
                return preview
            }
        }
        
        return nil
    }
}
