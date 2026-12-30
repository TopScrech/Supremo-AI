import ScrechKit

struct ChatMessageRow: View, Equatable {
    let message: ChatMessage
    let isResponding: Bool
    let editAction: (() -> Void)?
    let regenerateAction: (() -> Void)?
    
    // Rows that didn't change are skipped while the last one is being written
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.message == rhs.message &&
        lhs.isResponding == rhs.isResponding &&
        (lhs.editAction == nil) == (rhs.editAction == nil) &&
        (lhs.regenerateAction == nil) == (rhs.regenerateAction == nil)
    }
    
    var body: some View {
        switch message.role {
        case .user:
            UserMessageView(message: message, editAction: editAction)
            
        case .assistant:
            AssistantMessageView(message: message, isResponding: isResponding, regenerateAction: regenerateAction)
            
        case .rag:
            ChatDisclosureRow("Used documents", systemImage: "doc.text.magnifyingglass", text: message.text)
            
        case .system:
            Text(message.text)
                .footnote()
                .secondary()
        }
    }
}
