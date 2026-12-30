import Foundation

/// Splits markdown into blocks, accepting the unfinished text of a reply that is still being written
nonisolated struct MarkdownParser {
    private var blocks: [MarkdownBlock] = []
    private var paragraph: [String] = []
    private var listIndents: [Int] = []
    
    static func blocks(in markdown: String) -> [MarkdownBlock] {
        var parser = MarkdownParser()
        parser.parse(markdown.components(separatedBy: .newlines))
        return parser.blocks
    }
    
    private mutating func parse(_ lines: [String]) {
        var index = 0
        
        while index < lines.count {
            let line = lines[index]
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            let indent = line.prefix { $0 == " " || $0 == "\t" }.reduce(0) { $0 + ($1 == "\t" ? 4 : 1) }
            index += 1
            
            if trimmed.isEmpty {
                finishParagraph()
            } else if let fence = Self.fence(in: trimmed) {
                finishParagraph()
                var code: [String] = []
                
                while index < lines.count, !Self.closes(fence, line: lines[index]) {
                    code.append(Self.removingIndent(indent, from: lines[index]))
                    index += 1
                }
                
                index += 1
                let language = trimmed.drop { $0 == fence.first }.trimmingCharacters(in: .whitespaces)
                blocks.append(.code(language: language.isEmpty ? nil : language, text: code.joined(separator: "\n")))
            } else if let item = Self.listItem(in: trimmed) {
                finishParagraph()
                blocks.append(.listItem(marker: item.marker, depth: listDepth(for: indent), text: item.text))
            } else if indent > 0, paragraph.isEmpty, !listIndents.isEmpty, case .listItem(let marker, let depth, let text)? = blocks.last {
                blocks[blocks.count - 1] = .listItem(marker: marker, depth: depth, text: text + "\n" + trimmed)
            } else {
                if indent == 0 {
                    listIndents = []
                }
                
                if let heading = Self.heading(in: trimmed) {
                    finishParagraph()
                    blocks.append(heading)
                } else if Self.isDivider(trimmed) {
                    finishParagraph()
                    blocks.append(.divider)
                } else if trimmed.hasPrefix(">") {
                    finishParagraph()
                    appendQuote(trimmed.dropFirst().trimmingCharacters(in: .whitespaces))
                } else if trimmed.contains("|"), index < lines.count, Self.isTableSeparator(lines[index]) {
                    finishParagraph()
                    var rows = [Self.cells(in: trimmed)]
                    index += 1
                    
                    while index < lines.count, lines[index].contains("|") {
                        rows.append(Self.cells(in: lines[index]))
                        index += 1
                    }
                    
                    blocks.append(.table(rows))
                } else {
                    paragraph.append(trimmed)
                }
            }
        }
        
        finishParagraph()
    }
    
    private mutating func finishParagraph() {
        guard !paragraph.isEmpty else { return }
        blocks.append(.paragraph(paragraph.joined(separator: "\n")))
        paragraph = []
    }
    
    private mutating func appendQuote(_ text: String) {
        if case .quote(let previous)? = blocks.last {
            blocks[blocks.count - 1] = .quote(previous + "\n" + text)
        } else {
            blocks.append(.quote(text))
        }
    }
    
    private mutating func listDepth(for indent: Int) -> Int {
        while let last = listIndents.last, last > indent {
            listIndents.removeLast()
        }
        
        if listIndents.last != indent {
            listIndents.append(indent)
        }
        
        return listIndents.count - 1
    }
    
    private static func fence(in line: String) -> String? {
        ["```", "~~~"].first { line.hasPrefix($0) }
    }
    
    private static func closes(_ fence: String, line: String) -> Bool {
        let line = line.trimmingCharacters(in: .whitespaces)
        return line.hasPrefix(fence) && line.allSatisfy { $0 == fence.first }
    }
    
    private static func removingIndent(_ indent: Int, from line: String) -> String {
        let removable = line.prefix(indent).prefix { $0 == " " }.count
        return String(line.dropFirst(removable))
    }
    
    private static func heading(in line: String) -> MarkdownBlock? {
        let level = line.prefix { $0 == "#" }.count
        guard 1...6 ~= level, line.dropFirst(level).first == " " else { return nil }
        return .heading(level: level, text: line.dropFirst(level).trimmingCharacters(in: .whitespaces))
    }
    
    private static func listItem(in line: String) -> (marker: String, text: String)? {
        if let bullet = line.first, "-*+•".contains(bullet), line.dropFirst().first == " ", !isDivider(line) {
            return ("•", line.dropFirst().trimmingCharacters(in: .whitespaces))
        }
        
        let number = line.prefix { $0.isASCII && $0.isNumber }
        let rest = line.dropFirst(number.count)
        
        guard 1...4 ~= number.count, let delimiter = rest.first, ".)".contains(delimiter), rest.dropFirst().first == " " else { return nil }
        return (number + ".", rest.dropFirst().trimmingCharacters(in: .whitespaces))
    }
    
    private static func isDivider(_ line: String) -> Bool {
        let characters = line.filter { !$0.isWhitespace }
        guard characters.count >= 3, let first = characters.first, "-*_".contains(first) else { return false }
        return characters.allSatisfy { $0 == first }
    }
    
    private static func isTableSeparator(_ line: String) -> Bool {
        line.contains("-") && line.contains("|") && line.allSatisfy { "|-: \t".contains($0) }
    }
    
    private static func cells(in line: String) -> [String] {
        var line = line.trimmingCharacters(in: .whitespaces)
        if line.hasPrefix("|") { line.removeFirst() }
        if line.hasSuffix("|") { line.removeLast() }
        return line.split(separator: "|", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
    }
}
