import ScrechKit

struct UserMessageView: View {
    @AppStorage(AppStorageKey.devMode) private var devMode = false
    
    let message: ChatMessage
    let editAction: (() -> Void)?
    
    var body: some View {
        VStack(alignment: .trailing) {
            if !message.attachments.isEmpty {
                MessageAttachmentsView(message.attachments)
            }
            
            if !message.text.isEmpty {
                Text(message.text)
                    .textSelection(.enabled)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.fill.tertiary, in: .rect(cornerRadius: 20))
            }
            
            HStack(spacing: 14) {
                if devMode {
                    MessageMetrics(message)
                }
                
                Text(message.createdAt, format: .dateTime.hour().minute())
                
                HStack(spacing: 0) {
                    if let editAction {
                        Button("Edit", systemImage: "pencil", action: editAction)
                            .buttonStyle(MessageActionButtonStyle())
                            .labelStyle(.iconOnly)
                    }
                    
                    if !message.text.isEmpty {
                        CopyButton(message.text)
                    }
                }
                .padding(.leading, -14)
                .padding(.trailing, -MessageActionButtonStyle.tapPadding)
            }
            .caption()
            .secondary()
            .padding(.horizontal, 6)
        }
        .padding(.leading, 60)
        .frame(maxWidth: .infinity, alignment: .trailing)
    }
}
