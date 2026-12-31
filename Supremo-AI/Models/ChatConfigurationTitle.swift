extension ChatConfiguration {
    static let placeholderTitle = "New Chat"
    static let sampleTitle = "Local Assistant"
    
    /// Names a chat after its first message, unless it already has a name
    mutating func applyAutomaticTitle() {
        guard titleSource == .placeholder, let message = messages.first(where: { $0.role == .user }) else { return }
        
        let shortenedTitle = ChatTitleGenerator.shortened(message.text)
        guard !shortenedTitle.isEmpty else { return }
        
        title = shortenedTitle
        titleSource = .automatic
    }
    
    /// Lets the next message name the chat again
    mutating func resetAutomaticTitle() {
        guard titleSource != .custom else { return }
        title = Self.placeholderTitle
        titleSource = .placeholder
    }
    
    /// Chats saved by earlier versions don't know where their name came from
    mutating func resolveTitleSource() {
        guard titleSource == nil else { return }
        titleSource = [Self.placeholderTitle, Self.sampleTitle].contains(title) ? .placeholder : .custom
        applyAutomaticTitle()
    }
}
