import ScrechKit

struct MarkdownBlockView: View {
    private let block: MarkdownBlock
    
    init(_ block: MarkdownBlock) {
        self.block = block
    }
    
    var body: some View {
        switch block {
        case .paragraph(let text):
            MarkdownText(text)
            
        case .heading(let level, let text):
            MarkdownText(text)
                .font(level == 1 ? .title2 : level == 2 ? .title3 : .headline)
                .bold()
                .padding(.top, 4)
                .accessibilityAddTraits(.isHeader)
            
        case .code(let language, let text):
            MarkdownCodeBlockView(text, language: language)
            
        case .listItem(let marker, let depth, let text):
            HStack(alignment: .firstTextBaseline) {
                Text(marker)
                    .secondary()
                    .monospacedDigit()
                
                MarkdownText(text)
            }
            .padding(.leading, Double(depth) * 20)
            
        case .quote(let text):
            MarkdownText(text)
                .secondary()
                .padding(.leading, 12)
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(.quaternary)
                        .frame(width: 3)
                }
            
        case .table(let rows):
            MarkdownTableView(rows)
            
        case .divider:
            Divider()
        }
    }
}
