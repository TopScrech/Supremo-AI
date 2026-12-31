/// How a model family separates the turns of a conversation
nonisolated struct ChatTurnFormat {
    let userMarker: String
    let replyEnd: String
    /// Follows the marker that opens a reply, for formats that leave it to the model
    var replySeparator = "\n"
    /// Text around the system prompt, nil when the family has no system role
    var systemTurn: (start: String, end: String)?
    
    init?(_ promptFormat: String) {
        if promptFormat.contains("<|start_header_id|>user") {
            userMarker = "<|start_header_id|>user"
            replyEnd = "<|eot_id|>"
            replySeparator = "\n\n"
            systemTurn = ("<|start_header_id|>system<|end_header_id|>\n", "<|eot_id|>")
        } else if promptFormat.contains("<|im_start|>user") {
            userMarker = "<|im_start|>user"
            replyEnd = "<|im_end|>\n"
            systemTurn = ("<|im_start|>system\n", "<|im_end|>\n")
        } else if promptFormat.contains("<|turn>user") {
            userMarker = "<|turn>user"
            replyEnd = "<turn|>\n"
            systemTurn = ("<|turn>system\n", "<turn|>\n")
        } else if promptFormat.contains("<start_of_turn>user") {
            userMarker = "<start_of_turn>user"
            replyEnd = "<end_of_turn>\n"
        } else if promptFormat.contains("<|user|>"), promptFormat.contains("<|end|>") {
            userMarker = "<|user|>"
            replyEnd = "<|end|>\n"
            systemTurn = ("<|system|>\n", "<|end|>\n")
        } else if promptFormat.contains("<｜User｜>") {
            userMarker = "<｜User｜>"
            replyEnd = "<｜end▁of▁sentence｜>"
            replySeparator = ""
            systemTurn = ("", "")
        } else {
            return nil
        }
    }
}
