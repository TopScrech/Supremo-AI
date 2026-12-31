import Foundation

extension [RAGDocument] {
    /// Puts the documents before a prompt that may need them
    func addingContext(to prompt: String) -> String {
        guard !isEmpty else { return prompt }
        
        let contextText = self
            .map { "\($0.title)\n\($0.text)" }
            .joined(separator: "\n\n")
        
        return """
        Use the following context when it is relevant.
        
        \(contextText)
        
        User prompt:
        \(prompt)
        """
    }
}
