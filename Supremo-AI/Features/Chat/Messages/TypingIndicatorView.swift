import ScrechKit

struct TypingIndicatorView: View {
    var body: some View {
        Image(systemName: "ellipsis")
            .title2()
            .secondary()
            .symbolEffect(.variableColor.iterative)
            .accessibilityLabel("Waiting for a reply")
    }
}

#Preview {
    TypingIndicatorView()
}
