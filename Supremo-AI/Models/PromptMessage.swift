import Foundation

/// One turn of the conversation sent to a model
nonisolated struct PromptMessage: Equatable {
    var isReply = false
    var text: String
    /// Map searches made before a reply, for engines with native tools
    var mapSearches: [MapSearch] = []
    var imageURLs: [URL] = []
    
    /// Chat formats expect turns to alternate, starting and ending with the user
    static func alternating(_ messages: [PromptMessage]) -> [PromptMessage] {
        messages.reduce(into: []) { result, message in
            if let last = result.last, last.isReply == message.isReply {
                result[result.count - 1].text = [last.text, message.text].filter { !$0.isEmpty }.joined(separator: "\n\n")
                result[result.count - 1].mapSearches += message.mapSearches
                result[result.count - 1].imageURLs += message.imageURLs
            } else if !result.isEmpty || !message.isReply {
                result.append(message)
            }
        }
    }
}
