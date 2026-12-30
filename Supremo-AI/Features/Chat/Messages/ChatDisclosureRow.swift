import ScrechKit

/// A quiet row in the transcript that expands to show how a reply came together
struct ChatDisclosureRow: View {
    private let title: String
    private let systemImage: String
    private let text: String
    private let isActive: Bool
    
    init(_ title: String, systemImage: String, text: String, isActive: Bool = false) {
        self.title = title
        self.systemImage = systemImage
        self.text = text
        self.isActive = isActive
    }
    
    @State private var isExpanded = false
    
    var body: some View {
        VStack(alignment: .leading) {
            Button(action: toggle) {
                HStack {
                    Image(systemName: systemImage)
                        .symbolEffect(.pulse, isActive: isActive)
                    
                    Text(title)
                        .monospacedDigit()
                    
                    Image(systemName: "chevron.right")
                        .caption2()
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
            
            if isExpanded {
                MarkdownView(text, isStreaming: isActive)
                    .padding(.leading, 12)
                    .overlay(alignment: .leading) {
                        Capsule()
                            .fill(.quaternary)
                            .frame(width: 2)
                    }
                    .transition(.opacity)
            }
        }
        .subheadline()
        .secondary()
    }
    
    private func toggle() {
        withAnimation(.snappy) {
            isExpanded.toggle()
        }
    }
}
