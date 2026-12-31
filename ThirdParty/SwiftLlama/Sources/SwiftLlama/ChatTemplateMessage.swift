public struct ChatTemplateMessage {
    let role: String
    let content: String

    public init(role: String, content: String) {
        self.role = role
        self.content = content
    }
}
