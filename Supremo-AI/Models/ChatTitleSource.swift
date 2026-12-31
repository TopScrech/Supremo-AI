/// Where a chat's name came from
enum ChatTitleSource: String, Codable {
    /// The name every new chat starts with
    case placeholder
    /// The beginning of the first message
    case automatic
    /// Written by the chat's model
    case generated
    /// Typed by the user, never replaced
    case custom
}
