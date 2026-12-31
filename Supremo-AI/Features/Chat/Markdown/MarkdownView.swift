import SwiftUI

struct MarkdownView: View {
    private let blocks: [MarkdownBlock]
    
    init(_ markdown: String, isStreaming: Bool = false) {
        let markdown = MathMarkdown.converted(markdown, isStreaming: isStreaming)
        blocks = MarkdownParser.blocks(in: isStreaming ? StreamingMarkdown.completed(markdown) : markdown)
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(blocks.enumerated(), id: \.offset) {
                MarkdownBlockView($0.element)
            }
        }
        .textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview {
    ScrollView {
        MarkdownView("""
        ## Heading
        Text with **bold** and `code`
        
        1. First
           - Nested
        2. Second
        
        ```swift
        let answer = 42
        ```
        """)
        .scenePadding()
    }
}
