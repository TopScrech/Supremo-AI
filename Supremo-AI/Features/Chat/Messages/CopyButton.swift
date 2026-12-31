import ScrechKit

struct CopyButton: View {
    private let text: String
    
    init(_ text: String) {
        self.text = text
    }
    
    @State private var copyCount = 0
    @State private var isCopied = false
    
    var body: some View {
        Button(action: copy) {
            ZStack {
                // The larger symbol keeps the frame, so nothing around the button moves
                Image(systemName: "square.on.square")
                    .hidden()
                
                Image(systemName: isCopied ? "checkmark" : "square.on.square")
            }
        }
        .buttonStyle(MessageActionButtonStyle())
        .accessibilityLabel(isCopied ? "Copied" : "Copy")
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
    
    private func copy() {
        Pasteboard.copy(text)
        copyCount += 1
    }
}
