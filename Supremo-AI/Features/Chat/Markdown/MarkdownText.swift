import SwiftUI

/// Inline markdown, such as bold text, links and code
struct MarkdownText: View {
    private let text: String
    
    init(_ text: String) {
        self.text = text
    }
    
    var body: some View {
        Text(attributedText)
    }
    
    private var attributedText: AttributedString {
        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace,
            failurePolicy: .returnPartiallyParsedIfPossible
        )
        
        guard var result = try? AttributedString(markdown: text, options: options) else {
            return AttributedString(text)
        }
        
        for run in result.runs where run.inlinePresentationIntent?.contains(.code) == true {
            result[run.range].foregroundColor = .secondary
        }
        
        return result
    }
}
