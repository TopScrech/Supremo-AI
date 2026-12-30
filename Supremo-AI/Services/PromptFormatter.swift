import Foundation

nonisolated enum PromptFormatter {
    private static let placeholder = "{prompt}"
    
    /// Fills a `{prompt}` format, adding the system prompt the way the format's model family expects it
    static func format(_ promptFormat: String, systemPrompt: String, prompt: String) -> String {
        let format = promptFormat
            .replacing("{{prompt}}", with: placeholder)
            .replacing("\\n", with: "\n")
        
        // A format without the placeholder would drop the message
        guard format.contains(placeholder) else {
            return contentWithSystemPrompt(systemPrompt, prompt: prompt)
        }
        
        guard !systemPrompt.isEmpty else {
            return format.replacing(placeholder, with: prompt)
        }
        
        guard let turn = systemTurn(for: format, systemPrompt: systemPrompt),
              let userTurn = format.range(of: turn.userMarker) else {
            // Gemma 2, Gemma 3 and plain text formats have no system role
            return format.replacing(placeholder, with: contentWithSystemPrompt(systemPrompt, prompt: prompt))
        }
        
        let beforeUserTurn = format[..<userTurn.lowerBound]
        let fromUserTurn = format[userTurn.lowerBound...].replacing(placeholder, with: prompt)
        return beforeUserTurn + turn.text + fromUserTurn
    }
    
    private static func contentWithSystemPrompt(_ systemPrompt: String, prompt: String) -> String {
        systemPrompt.isEmpty ? prompt : "\(systemPrompt)\n\n\(prompt)"
    }
    
    private static func systemTurn(for format: String, systemPrompt: String) -> (userMarker: String, text: String)? {
        if format.contains("<|start_header_id|>user") {
            return ("<|start_header_id|>user", "<|start_header_id|>system<|end_header_id|>\n\(systemPrompt)<|eot_id|>")
        }
        
        if format.contains("<|im_start|>user") {
            return ("<|im_start|>user", "<|im_start|>system\n\(systemPrompt)<|im_end|>\n")
        }
        
        if format.contains("<|turn>user") {
            return ("<|turn>user", "<|turn>system\n\(systemPrompt)<turn|>\n")
        }
        
        if format.contains("<|user|>"), format.contains("<|end|>") {
            return ("<|user|>", "<|system|>\n\(systemPrompt)<|end|>\n")
        }
        
        if format.contains("<｜User｜>") {
            return ("<｜User｜>", systemPrompt)
        }
        
        return nil
    }
}
