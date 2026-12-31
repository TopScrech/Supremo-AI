/// Where a chat's name came from, a custom one is never replaced
enum ChatTitleSource: String, Codable {
    case placeholder, automatic, custom
}
