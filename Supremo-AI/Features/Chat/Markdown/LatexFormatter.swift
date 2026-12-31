import Foundation

/// Writes a LaTeX expression as plain text, such as `x²` for `x^2`
nonisolated struct LatexFormatter {
    private let characters: [Character]
    private var index = 0
    
    private init(_ latex: String) {
        characters = Array(latex)
    }
    
    static func text(from latex: String) -> String {
        var formatter = LatexFormatter(latex)
        
        return formatter.expression()
            .components(separatedBy: "\n")
            .map { $0.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }
    
    private mutating func expression() -> String {
        var result = ""
        
        while index < characters.count {
            result += element()
        }
        
        return result
    }
    
    private mutating func element() -> String {
        let character = characters[index]
        index += 1
        
        switch character {
        case "\\": return command()
        case "{":
            index -= 1
            return Self.formatted(argument())
        case "}", "$": return ""
        case "&", "~", "\n", "\t", "\r", "\r\n": return " "
        case "^": return script(LatexSymbols.superscripts, marker: "^")
        case "_": return script(LatexSymbols.subscripts, marker: "_")
        case "-": return "−"
        case "*": return "∗"
        case "|": return "∣"
        case "'": return "′"
        default: return String(character)
        }
    }
    
    private mutating func command() -> String {
        guard index < characters.count else { return "" }
        let start = index
        
        while index < characters.count, characters[index].isASCII, characters[index].isLetter {
            index += 1
        }
        
        guard index > start else {
            let symbol = characters[index]
            index += 1
            
            switch symbol {
            case "\\": return "\n"
            case ",", ";", ":", " ": return " "
            case "!": return ""
            case "|": return "‖"
            default: return String(symbol)
            }
        }
        
        let name = String(characters[start..<index])
        
        if let symbol = LatexSymbols.operators[name] {
            return " \(symbol) "
        }
        
        if let symbol = LatexSymbols.symbols[name] {
            return symbol
        }
        
        if LatexSymbols.functions.contains(name) {
            let next = index < characters.count ? characters[index] : " "
            return "(^_{".contains(next) ? name : name + " "
        }
        
        if LatexSymbols.text.contains(name) {
            return argument()
        }
        
        if let accent = LatexSymbols.accents[name] {
            let text = Self.formatted(argument())
            return text.count == 1 ? text + accent : text
        }
        
        if LatexSymbols.ignored.contains(name) {
            skipInvisibleDelimiter(after: name)
            return ""
        }
        
        switch name {
        case "frac", "dfrac", "tfrac", "cfrac":
            let numerator = Self.grouped(Self.formatted(argument()))
            let denominator = Self.grouped(Self.formatted(argument()))
            return "\(numerator)/\(denominator)"
            
        case "sqrt":
            let degree = optionalArgument()
            let radicand = Self.grouped(Self.formatted(argument()))
            return (degree.map { Self.shifted(Self.formatted($0), using: LatexSymbols.superscripts, marker: "") } ?? "") + "√" + radicand
            
        case "binom", "dbinom", "tbinom":
            let total = Self.formatted(argument())
            return "(\(total) choose \(Self.formatted(argument())))"
            
        case "mathbb":
            let letter = argument()
            return LatexSymbols.blackboard[letter] ?? letter
            
        case "pmod":
            return " (mod \(Self.formatted(argument())))"
            
        case "xrightarrow":
            return " —\(Self.formatted(argument()))→ "
            
        case "begin", "end":
            // Column alignment follows the name of an array
            if argument() == "array", name == "begin" {
                _ = argument()
            }
            return " "
            
        default:
            return name
        }
    }
    
    /// `\left.` and `\right.` stand for a missing bracket
    private mutating func skipInvisibleDelimiter(after name: String) {
        if name == "left" || name == "right", index < characters.count, characters[index] == "." {
            index += 1
        }
    }
    
    private mutating func script(_ map: [Character: Character], marker: String) -> String {
        let text = Self.formatted(argument())
        
        if marker == "^", text == "∘" || text == "°" {
            return "°"
        }
        
        if marker == "^", !text.isEmpty, text.allSatisfy({ $0 == "′" }) {
            return text
        }
        
        return Self.shifted(text, using: map, marker: marker)
    }
    
    /// The next braced group, command or character, without its braces
    private mutating func argument() -> String {
        while index < characters.count, characters[index].isWhitespace {
            index += 1
        }
        
        guard index < characters.count else { return "" }
        let start = index
        
        if characters[index] == "{" {
            var depth = 0
            
            while index < characters.count {
                let character = characters[index]
                index += 1
                
                if character == "\\" {
                    index = min(index + 1, characters.count)
                } else if character == "{" {
                    depth += 1
                } else if character == "}" {
                    depth -= 1
                    if depth == 0 { return String(characters[(start + 1)..<(index - 1)]) }
                }
            }
            
            return String(characters[(start + 1)...])
        }
        
        if characters[index] == "\\" {
            _ = element()
        } else {
            index += 1
        }
        
        return String(characters[start..<index])
    }
    
    private mutating func optionalArgument() -> String? {
        guard index < characters.count, characters[index] == "[",
              let end = characters[index...].firstIndex(of: "]") else { return nil }
        
        defer { index = end + 1 }
        return String(characters[(index + 1)..<end])
    }
    
    private static func formatted(_ latex: String) -> String {
        text(from: latex)
    }
    
    private static func shifted(_ text: String, using map: [Character: Character], marker: String) -> String {
        let shifted = text.filter { $0 != " " }.compactMap { map[$0] }
        guard shifted.count < text.count(where: { $0 != " " }) else { return String(shifted) }
        // Subscripts such as x_total stay readable without brackets
        return marker + (marker == "^" && text.count > 1 ? "(\(text))" : grouped(text))
    }
    
    /// Keeps the meaning of an expression that no longer has a line above or below it
    private static func grouped(_ text: String) -> String {
        let isSimple = text.allSatisfy { $0.isLetter || $0.isNumber || ".,∞°′".contains($0) }
        // 1/2a could also mean half of a
        let isProduct = text.first?.isNumber == true && text.contains(where: \.isLetter)
        return isSimple && !isProduct ? text : "(\(text))"
    }
}
