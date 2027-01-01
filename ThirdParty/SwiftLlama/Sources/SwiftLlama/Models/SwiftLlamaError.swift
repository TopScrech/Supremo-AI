import Foundation

public enum SwiftLlamaError: Error {
    case decodeError
    case contextExceeded(tokens: Int, contextLength: Int)
    case imageError
    case others(String)
}

extension SwiftLlamaError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .decodeError: "The model couldn't process this conversation"
        case let .contextExceeded(tokens, contextLength): "This conversation takes \(tokens) tokens, but the context length is \(contextLength). Start a new chat, attach less or increase the context length in Chat Settings"
        case .imageError: "The model couldn't read the attached image"
        case .others(let message): message
        }
    }
}
