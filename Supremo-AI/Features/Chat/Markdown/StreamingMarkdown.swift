import Foundation

/// Tidies markdown that is still being written, so markers such as `**` don't flash before their closing half arrives
nonisolated enum StreamingMarkdown {
    static func completed(_ markdown: String) -> String {
        var lines = markdown.components(separatedBy: "\n")
        let fenceCount = lines.count { $0.trimmingCharacters(in: .whitespaces).hasPrefix("```") }
        
        // Code is shown exactly as written
        guard fenceCount.isMultiple(of: 2), let lastLine = lines.popLast() else { return markdown }
        
        if !isUnfinishedMarker(lastLine.trimmingCharacters(in: .whitespaces), hasTextBefore: !lines.isEmpty) {
            lines.append(closingInlineMarkers(in: lastLine))
        }
        
        return lines.joined(separator: "\n")
    }
    
    /// A list, heading, quote or fence marker whose text hasn't arrived yet
    private static func isUnfinishedMarker(_ line: String, hasTextBefore: Bool) -> Bool {
        guard !line.isEmpty else { return false }
        
        if line.allSatisfy({ "*-+#>`~_ \t".contains($0) }) {
            return true
        }
        
        let rest = line.drop { $0.isASCII && $0.isNumber }
        guard rest.count < line.count else { return false }
        return rest.isEmpty ? hasTextBefore : rest == "." || rest == ")"
    }
    
    private static func closingInlineMarkers(in line: String) -> String {
        let characters = Array(line)
        let indent = characters.prefix { $0.isWhitespace }.count
        var result = String(characters[..<indent])
        var openMarkers: [String] = []
        var index = indent
        
        // The bullet itself isn't emphasis
        if index + 1 < characters.count, characters[index] == "*", characters[index + 1] == " " {
            result += "* "
            index += 2
        }
        
        while index < characters.count {
            let character = characters[index]
            
            if character == "`" {
                guard let end = characters[(index + 1)...].firstIndex(of: "`") else {
                    let code = String(characters[(index + 1)...])
                    result += code.isEmpty ? "" : "`\(code)`"
                    break
                }
                
                result += String(characters[index...end])
                index = end + 1
                continue
            }
            
            guard character == "*" else {
                result.append(character)
                index += 1
                continue
            }
            
            let run = characters[index...].prefix { $0 == "*" }.count
            let previous = index > indent ? characters[index - 1] : " "
            let end = index + run
            let next = end < characters.count ? characters[end] : nil
            var remaining = run
            index = end
            
            while let marker = openMarkers.last, marker.count <= remaining, !previous.isWhitespace {
                result += marker
                remaining -= marker.count
                openMarkers.removeLast()
            }
            
            // Half of a marker at the very end, the rest comes with the next characters
            guard remaining > 0, let next else { continue }
            
            let marker = String(repeating: "*", count: remaining)
            result += marker
            
            let isInsideWord = (previous.isLetter || previous.isNumber) && (next.isLetter || next.isNumber)
            
            if !next.isWhitespace, !isInsideWord, remaining <= 3 {
                openMarkers.append(marker)
            }
        }
        
        guard !openMarkers.isEmpty else { return result }
        
        // A closing marker after a space wouldn't count as one
        while result.last?.isWhitespace == true {
            result.removeLast()
        }
        
        return result + openMarkers.reversed().joined()
    }
}
