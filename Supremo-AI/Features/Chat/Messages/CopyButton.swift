import ScrechKit

struct CopyButton: View {
    private let text: String
    
    init(_ text: String) {
        self.text = text
    }
    
    @State private var copyCount = 0
    @State private var isCopied = false
    
    var body: some View {
        Button(isCopied ? "Copied" : "Copy", systemImage: isCopied ? "checkmark" : "square.on.square") {
            Pasteboard.copy(text)
            copyCount += 1
        }
        .buttonStyle(.plain)
        .labelStyle(.iconOnly)
        .caption()
        .secondary()
        .contentTransition(.symbolEffect(.replace))
        .sensoryFeedback(.success, trigger: copyCount)
        .task(id: copyCount) {
            guard copyCount > 0 else { return }
            
            isCopied = true
            try? await Task.sleep(for: .seconds(1.5))
            
            if !Task.isCancelled {
                isCopied = false
            }
        }
    }
}
