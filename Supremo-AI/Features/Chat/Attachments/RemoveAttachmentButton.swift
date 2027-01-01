import ScrechKit

struct RemoveAttachmentButton: View {
    let action: () -> Void
    
    var body: some View {
        Button("Remove", systemImage: "xmark.circle.fill", action: action)
            .buttonStyle(.plain)
            .labelStyle(.iconOnly)
            .symbolRenderingMode(.palette)
            .foregroundStyle(.white, .black.opacity(0.6))
            .padding(4)
            .contentShape(.rect)
    }
}
