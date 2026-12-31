import Foundation

/// The beginning of a markdown text as a single line without markers
nonisolated enum MarkdownPreview {
    private static let maximumLength = 300
    
    static func text(from markdown: String) -> String {
        // The cut can fall inside bold text or math, just like in a reply that is still being written
        let start = MathMarkdown.converted(String(markdown.prefix(maximumLength)), isStreaming: true)
        
        return MarkdownParser.blocks(in: StreamingMarkdown.completed(start))
            .map(text)
            .joined(separator: " ")
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }
    
    private static func text(of block: MarkdownBlock) -> String {
        switch block {
        case .paragraph(let text), .heading(_, let text), .quote(let text): inlineText(text)
        case .listItem(let marker, _, let text): marker + " " + inlineText(text)
        case .code(_, let text): text
        case .table(let rows): rows.joined().map(inlineText).joined(separator: " ")
        case .divider: ""
        }
    }
    
    private static func inlineText(_ markdown: String) -> String {
        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace,
            failurePolicy: .returnPartiallyParsedIfPossible
        )
        
        guard let text = try? AttributedString(markdown: markdown, options: options) else { return markdown }
        return String(text.characters)
    }
}
