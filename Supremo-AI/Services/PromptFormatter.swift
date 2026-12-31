import Foundation

nonisolated enum PromptFormatter {
    private static let placeholder = "{prompt}"
    /// Tells larger Gemma 4 models to answer right away, so it only belongs before the new reply
    static let emptyThought = "<|channel>thought\n<channel|>"
    
    /// Fills a `{prompt}` format with alternating turns, adding the system prompt the way the format's model family expects it
    static func format(_ promptFormat: String, systemPrompt: String, messages: [PromptMessage]) -> String {
        let format = promptFormat
            .replacing("{{prompt}}", with: placeholder)
            .replacing("\\n", with: "\n")
        
        guard let placeholderRange = format.range(of: placeholder) else {
            // A format without the placeholder would drop the messages
            return contentWithSystemPrompt(systemPrompt, prompt: transcript(of: messages))
        }
        
        guard let turns = ChatTurnFormat(format),
              let userTurn = format.range(of: turns.userMarker), userTurn.lowerBound < placeholderRange.lowerBound else {
            // Plain text formats have a single place for the whole conversation
            return format.replacing(placeholder, with: contentWithSystemPrompt(systemPrompt, prompt: transcript(of: messages)))
        }
        
        let userStart = format[userTurn.lowerBound..<placeholderRange.lowerBound]
        let replyStart = String(format[placeholderRange.upperBound...])
        var pastReplyStart = replyStart.replacing(emptyThought, with: "")
        
        if pastReplyStart.last?.isNewline != true {
            pastReplyStart += turns.replySeparator
        }
        
        var messages = messages
        var result = String(format[..<userTurn.lowerBound])
        
        if !systemPrompt.isEmpty {
            if let systemTurn = turns.systemTurn {
                result += systemTurn.start + systemPrompt + systemTurn.end
            } else if !messages.isEmpty {
                messages[0].text = contentWithSystemPrompt(systemPrompt, prompt: messages[0].text)
            }
        }
        
        for (index, message) in messages.enumerated() {
            if message.isReply {
                result += message.text + turns.replyEnd
            } else {
                result += userStart + message.text + (index == messages.count - 1 ? replyStart : pastReplyStart)
            }
        }
        
        return result
    }
    
    private static func contentWithSystemPrompt(_ systemPrompt: String, prompt: String) -> String {
        systemPrompt.isEmpty ? prompt : "\(systemPrompt)\n\n\(prompt)"
    }
    
    private static func transcript(of messages: [PromptMessage]) -> String {
        guard messages.count > 1 else { return messages.first?.text ?? "" }
        
        return messages
            .map { "\($0.isReply ? "Assistant" : "User"):\n\($0.text)" }
            .joined(separator: "\n\n")
    }
}
