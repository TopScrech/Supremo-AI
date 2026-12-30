import ScrechKit

struct UserMessageView: View {
    @AppStorage(AppStorageKey.devMode) private var devMode = false
    
    let message: ChatMessage
    let editAction: (() -> Void)?
    
    var body: some View {
        VStack(alignment: .trailing) {
            Text(message.text)
                .textSelection(.enabled)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.fill.tertiary, in: .rect(cornerRadius: 20))
            
            HStack(spacing: 14) {
                if devMode {
                    MessageMetrics(message)
                }
                
                Text(message.createdAt, format: .dateTime.hour().minute())
                
                if let editAction {
                    Button("Edit", systemImage: "pencil", action: editAction)
                        .buttonStyle(.plain)
                        .labelStyle(.iconOnly)
                }
                
                CopyButton(message.text)
            }
            .caption()
            .secondary()
            .padding(.horizontal, 6)
        }
        .padding(.leading, 60)
        .frame(maxWidth: .infinity, alignment: .trailing)
    }
}
