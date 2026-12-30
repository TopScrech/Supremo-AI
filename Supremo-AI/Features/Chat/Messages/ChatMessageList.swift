import ScrechKit

struct ChatMessageList: View {
    let messages: [ChatMessage]
    let hasEarlierMessages: Bool
    let isGenerating: Bool
    let canResend: Bool
    let showEarlierAction: () -> Void
    let editAction: (ChatMessage) -> Void
    let regenerateAction: () -> Void
    
    var body: some View {
        // Not lazy, estimated heights make the transcript jump while a reply is being written
        VStack(alignment: .leading, spacing: 24) {
            if hasEarlierMessages {
                Button("Show Earlier Messages", systemImage: "chevron.up", action: showEarlierAction)
                    .buttonStyle(.plain)
                    .subheadline()
                    .secondary()
                    .frame(maxWidth: .infinity)
            }
            
            ForEach(messages) { message in
                let isLast = message.id == messages.last?.id
                
                ChatMessageRow(
                    message: message,
                    isResponding: isLast && (isGenerating || message.targetText != nil),
                    editAction: canResend ? { editAction(message) } : nil,
                    regenerateAction: canResend && isLast ? regenerateAction : nil
                )
                .equatable()
                .id(message.id)
            }
        }
        .frame(maxWidth: 760)
        .frame(maxWidth: .infinity)
        .scenePadding()
    }
}
