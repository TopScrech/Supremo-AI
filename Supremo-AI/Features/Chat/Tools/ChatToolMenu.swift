import ScrechKit

/// Lists the tools that match what is being typed after a slash
struct ChatToolMenu: View {
    @Environment(ChatAppModel.self) private var appModel
    
    let tools: [ChatTool]
    let chat: ChatConfiguration
    let selectAction: (ChatTool) -> Void
    
    var body: some View {
        VStack(spacing: 0) {
            ForEach(tools) { tool in
                let unavailabilityReason = appModel.unavailabilityReason(of: tool, in: chat)
                
                Button {
                    selectAction(tool)
                } label: {
                    ChatToolRow(tool: tool, unavailabilityReason: unavailabilityReason)
                }
                .buttonStyle(.plain)
                .disabled(unavailabilityReason != nil)
            }
        }
        .padding(6)
#if os(visionOS)
        .background(.regularMaterial, in: .rect(cornerRadius: 24))
#else
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
#endif
    }
}
