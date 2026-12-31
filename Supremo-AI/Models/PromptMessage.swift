/// One turn of the conversation sent to a model
nonisolated struct PromptMessage: Equatable {
    var isReply = false
    var text: String
    /// Map searches made before a reply, for engines with native tools
    var mapSearches: [MapSearch] = []
    
    /// Chat formats expect turns to alternate, starting and ending with the user
    static func alternating(_ messages: [PromptMessage]) -> [PromptMessage] {
        messages.reduce(into: []) { result, message in
            if let last = result.last, last.isReply == message.isReply {
                result[result.count - 1].text += "\n\n" + message.text
                result[result.count - 1].mapSearches += message.mapSearches
            } else if !result.isEmpty || !message.isReply {
                result.append(message)
            }
        }
    }
}
