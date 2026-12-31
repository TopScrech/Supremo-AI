import Foundation

/// Replaces LaTeX math in markdown with plain text, leaving code and prices as they are
nonisolated struct MathMarkdown {
    private let characters: [Character]
    private let isStreaming: Bool
    private var index = 0
    private var result = ""
    
    private init(_ markdown: String, isStreaming: Bool) {
        characters = Array(markdown)
        self.isStreaming = isStreaming
    }
    
    static func converted(_ markdown: String, isStreaming: Bool) -> String {
        guard markdown.contains("$") || markdown.contains("\\") else { return markdown }
        var math = MathMarkdown(markdown, isStreaming: isStreaming)
        math.convert()
        return math.result
    }
    
    private mutating func convert() {
        var isLineStart = true
        
        while index < characters.count {
            if isLineStart, copyFencedCode() { continue }
            
            let character = characters[index]
            isLineStart = character.isNewline
            
            if character == "`" {
                copyInlineCode()
            } else if starts(with: "$$") {
                convertMath(from: "$$", to: "$$")
            } else if starts(with: "\\[") {
                convertMath(from: "\\[", to: "\\]")
            } else if starts(with: "\\(") {
                convertMath(from: "\\(", to: "\\)")
            } else if character == "$" {
                convertInlineMath()
            } else if character == "\\" {
                // An escaped character, or the first half of a delimiter that is still being written
                let isUnfinished = isStreaming && index + 1 == characters.count
                copy(upTo: isUnfinished ? index : index + (isNewline(at: index + 1) ? 1 : 2))
                if isUnfinished { index += 1 }
            } else {
                copy(upTo: index + 1)
            }
        }
    }
    
    private mutating func convertMath(from opening: String, to closing: String) {
        let start = index + opening.count
        
        guard let end = firstIndex(of: closing, from: start) else {
            if isStreaming {
                index = characters.count
            } else {
                copy(upTo: start)
            }
            return
        }
        
        append(String(characters[start..<end]))
        index = end + closing.count
    }
    
    private mutating func convertInlineMath() {
        let start = index + 1
        let end = characters[start...].firstIndex { $0 == "$" || $0.isNewline } ?? characters.count
        let latex = String(characters[start..<end])
        
        if end == characters.count {
            let isPrice = latex.first?.isNumber == true && !Self.hasCommands(latex)
            
            if isStreaming, !isPrice, latex.first != " ", Self.isMath(latex) {
                index = end
            } else {
                copy(upTo: start)
            }
            return
        }
        
        let next = end + 1 < characters.count ? characters[end + 1] : " "
        
        guard characters[end] == "$", !latex.isEmpty, latex.first != " ", latex.last != " ",
              !next.isNumber, !next.isLetter || latex.contains("\\"), Self.isMath(latex) else {
            copy(upTo: start)
            return
        }
        
        append(latex)
        index = end + 1
    }
    
    /// Words between two dollar signs are most likely prices
    private static func isMath(_ latex: String) -> Bool {
        hasCommands(latex) || !latex.contains(" ") || !latex.split(whereSeparator: { !$0.isLetter }).contains { $0.count > 1 }
    }
    
    private static func hasCommands(_ latex: String) -> Bool {
        latex.contains { "\\^_{".contains($0) }
    }
    
    /// Adds converted math so that markdown shows its characters as they are
    private mutating func append(_ latex: String) {
        let lines = LatexFormatter.text(from: latex).components(separatedBy: "\n").map { line in
            let escaped = line.reduce(into: "") {
                $0 += "\\`*_[]<~#".contains($1) ? "\\\($1)" : String($1)
            }
            
            return line.hasPrefix("+") || line.hasPrefix(">") ? "\\" + escaped : escaped
        }
        
        result += lines.joined(separator: "\n")
    }
    
    private mutating func copyFencedCode() -> Bool {
        let line = line(at: index)
        guard let fence = ["```", "~~~"].first(where: line.text.hasPrefix) else { return false }
        copy(upTo: line.next)
        
        while index < characters.count {
            let line = self.line(at: index)
            copy(upTo: line.next)
            
            if line.text.hasPrefix(fence), line.text.allSatisfy({ $0 == fence.first }) { break }
        }
        
        return true
    }
    
    private mutating func copyInlineCode() {
        let marker = String(characters[index...].prefix { $0 == "`" })
        let start = index + marker.count
        let lineEnd = characters[start...].firstIndex(where: \.isNewline) ?? characters.count
        
        if let end = firstIndex(of: marker, from: start), end < lineEnd {
            copy(upTo: end + marker.count)
        } else {
            // Code that is still being written
            copy(upTo: isStreaming && lineEnd == characters.count ? lineEnd : start)
        }
    }
    
    private mutating func copy(upTo end: Int) {
        let end = min(end, characters.count)
        result += String(characters[index..<end])
        index = end
    }
    
    private func line(at start: Int) -> (text: String, next: Int) {
        let end = characters[start...].firstIndex(where: \.isNewline) ?? characters.count
        return (String(characters[start..<end]).trimmingCharacters(in: .whitespaces), min(end + 1, characters.count))
    }
    
    private func isNewline(at position: Int) -> Bool {
        position < characters.count && characters[position].isNewline
    }
    
    private func starts(with text: String) -> Bool {
        characters[index...].starts(with: text)
    }
    
    private func firstIndex(of text: String, from start: Int) -> Int? {
        guard start < characters.count else { return nil }
        return characters.indices[start...].first { characters[$0...].starts(with: text) }
    }
}
