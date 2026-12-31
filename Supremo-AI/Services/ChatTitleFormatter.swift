import Foundation

nonisolated enum ChatTitleFormatter {
    private static let maximumShortenedLength = 40
    private static let maximumGeneratedLength = 60
    
    /// Kept short, since a phone needs seconds to read a longer one
    static let instructions = """
    Write a title of 2 to 5 words for the topic of the message, in the language of the message. Don't answer it. \
    Reply with only the title
    """
    
    static func prompt(for message: String) -> String {
        "Message:\n\(message.prefix(500))"
    }
    
    /// The beginning of the first message, cut at a whole word
    static func shortened(_ message: String) -> String {
        let text = message.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard text.count > maximumShortenedLength else { return text }
        
        let start = text.prefix(maximumShortenedLength + 1)
        let cut = start.lastIndex(of: " ").map { start[..<$0] } ?? start.dropLast()
        let end = cut.lastIndex { $0.isLetter || $0.isNumber }
        return (end.map { String(cut[...$0]) } ?? String(cut)) + "…"
    }
    
    /// Returns nil when a model wrote something other than a title
    static func cleaned(_ response: String) -> String? {
        let answer = AssistantReply(response).answer
        let text = answer.isEmpty ? response : answer
        
        guard var title = text.split(whereSeparator: \.isNewline).first.map(String.init),
              !title.contains("<") else { return nil }
        
        if let label = title.prefixMatch(of: #/\W*(?:title|название|заголовок)\W*:/#.ignoresCase()) {
            title.removeSubrange(label.range)
        }
        
        while let first = title.first, first.isWhitespace || "\"'“”«»*#`".contains(first) {
            title.removeFirst()
        }
        
        while let last = title.last, last.isWhitespace || "\"'“”«»*#`.".contains(last) {
            title.removeLast()
        }
        
        return title.isEmpty || title.count > maximumGeneratedLength ? nil : title
    }
}
