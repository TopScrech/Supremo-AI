extension ChatConfiguration {
    /// The latest message for the chat list, skipping replies that have no answer yet
    var lastMessagePreview: String? {
        for message in messages.reversed() {
            let preview: String
            
            switch message.role {
            case .user:
                preview = "You: " + message.text.prefix(300).split(whereSeparator: \.isWhitespace).joined(separator: " ")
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
