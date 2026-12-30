nonisolated enum MarkdownBlock: Equatable {
    case paragraph(String)
    case heading(level: Int, text: String)
    case code(language: String?, text: String)
    case listItem(marker: String, depth: Int, text: String)
    case quote(String)
    case table([[String]])
    case divider
}
