import Foundation
import llama

public enum ChatTemplateFormatter {
    /// Returns nil when llama.cpp doesn't recognize the template
    public static func format(template: String, messages: [ChatTemplateMessage]) -> String? {
        let strings = messages.map { (role: strdup($0.role), content: strdup($0.content)) }
        defer {
            for string in strings {
                free(string.role)
                free(string.content)
            }
        }

        let chatMessages = strings.map {
            llama_chat_message(role: UnsafePointer($0.role), content: UnsafePointer($0.content))
        }

        let characterCount = messages.reduce(0) { $0 + $1.content.utf8.count }
        var buffer = [CChar](repeating: 0, count: max(characterCount * 2, 4096))
        var result = llama_chat_apply_template(template, chatMessages, chatMessages.count, true, &buffer, Int32(buffer.count))

        if result > buffer.count {
            buffer = [CChar](repeating: 0, count: Int(result))
            result = llama_chat_apply_template(template, chatMessages, chatMessages.count, true, &buffer, Int32(buffer.count))
        }

        guard result > 0, result <= buffer.count else { return nil }
        let bytes = buffer.prefix(Int(result)).map { UInt8(bitPattern: $0) }
        return String(decoding: bytes, as: UTF8.self)
    }
}
