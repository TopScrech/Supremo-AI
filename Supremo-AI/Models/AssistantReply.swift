import Foundation

/// A model's raw output split into its reasoning and the answer
nonisolated struct AssistantReply: Equatable {
    var reasoning: String?
    var answer: String
    
    private static let tags = ["<think>", "</think>", "<|channel>", "<channel|>"]
    
    init(_ text: String, isStreaming: Bool = false) {
        let text = isStreaming ? Self.droppingPartialTag(from: text) : text
        
        if let reply = Self.parsedThinkTags(in: text) ?? Self.parsedChannels(in: text) {
            self = reply
        } else {
            answer = text
        }
    }
    
    private init(reasoning: String, answer: String) {
        let reasoning = reasoning.trimmingCharacters(in: .whitespacesAndNewlines)
        self.reasoning = reasoning.isEmpty ? nil : reasoning
        self.answer = answer.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    /// Tags appear letter by letter with the typing animation
    private static func droppingPartialTag(from text: String) -> String {
        guard let start = text.lastIndex(of: "<") else { return text }
        let tail = text[start...]
        return tags.contains { $0 != tail && $0.hasPrefix(tail) } ? String(text[..<start]) : text
    }
    
    private static func parsedThinkTags(in text: String) -> AssistantReply? {
        let opening = text.range(of: "<think>")
        let closing = text.range(of: "</think>", range: (opening?.upperBound ?? text.startIndex)..<text.endIndex)
        
        guard opening != nil || closing != nil else { return nil }
        
        // Some templates already open the tag in the prompt, so the reply only closes it
        let reasoningStart = opening?.upperBound ?? text.startIndex
        let beforeReasoning = opening.map { String(text[..<$0.lowerBound]) } ?? ""
        
        guard let closing else {
            return AssistantReply(reasoning: String(text[reasoningStart...]), answer: beforeReasoning)
        }
        
        return AssistantReply(
            reasoning: String(text[reasoningStart..<closing.lowerBound]),
            answer: beforeReasoning + String(text[closing.upperBound...])
        )
    }
    
    /// Gemma 4 writes `<|channel>thought`, the reasoning and `<channel|>` before the answer
    private static func parsedChannels(in text: String) -> AssistantReply? {
        let openingTag = "<|channel>"
        let closingTag = "<channel|>"
        let opening = text.range(of: openingTag)
        let closing = text.range(of: closingTag, options: .backwards)
        
        guard opening != nil || closing != nil else { return nil }
        
        let reasoningEnd = closing?.lowerBound ?? text.endIndex
        
        var reasoning = text[..<reasoningEnd]
            .replacing(openingTag, with: "")
            .replacing(closingTag, with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        
        if reasoning.hasPrefix("thought") {
            reasoning.removeFirst("thought".count)
        }
        
        return AssistantReply(reasoning: reasoning, answer: closing.map { String(text[$0.upperBound...]) } ?? "")
    }
}
