import ScrechKit

struct MarkdownCodeBlockView: View {
    private let text: String
    private let language: String?
    
    init(_ text: String, language: String?) {
        self.text = text
        self.language = language
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(language ?? "Code")
                    .caption()
                    .secondary()
                
                Spacer()
                
                CopyButton(text)
                    .padding(.trailing, -MessageActionButtonStyle.tapPadding)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            
            Divider()
            
            ScrollView(.horizontal) {
                Text(text)
                    .font(.callout.monospaced())
                    .fixedSize()
                    .padding(12)
            }
            .scrollIndicators(.hidden)
        }
        .background(.fill.quaternary, in: .rect(cornerRadius: 12))
    }
}
