import ScrechKit

struct ChatToolRow: View {
    let tool: ChatTool
    let unavailabilityReason: String?
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: tool.systemImage)
                .frame(width: 24)
                .secondary()
            
            VStack(alignment: .leading, spacing: 2) {
                Text(tool.token)
                    .bold()
                
                Text(unavailabilityReason ?? tool.summary)
                    .footnote()
                    .secondary()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .contentShape(.rect)
    }
}

#Preview {
    VStack {
        ChatToolRow(tool: .map, unavailabilityReason: nil)
        ChatToolRow(tool: .map, unavailabilityReason: "This model doesn't support tools")
    }
}
