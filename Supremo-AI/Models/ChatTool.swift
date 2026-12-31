import Foundation

/// A tool that can be asked for by starting a message with its token, such as `/map`
nonisolated enum ChatTool: CaseIterable, Identifiable {
    case map
    
    var id: Self { self }
    
    var token: String {
        switch self {
        case .map: "/map"
        }
    }
    
    var summary: String {
        switch self {
        case .map: "Find places with Apple Maps"
        }
    }
    
    var systemImage: String {
        switch self {
        case .map: "map"
        }
    }
    
    private var instruction: String {
        switch self {
        case .map: "Use the \(MapTool.name) tool for this"
        }
    }
    
    /// Tools matching a lone `/word` that is still being typed
    static func matching(_ prompt: String) -> [ChatTool] {
        guard prompt.first == "/", !prompt.contains(where: \.isWhitespace) else { return [] }
        return allCases.filter { $0.token.hasPrefix(prompt.lowercased()) }
    }
    
    /// A message without its token, which models don't know
    static func textWithoutToken(_ message: String) -> String {
        request(in: message)?.text ?? message
    }
    
    /// A message the way models get it, with an instruction in place of the token
    static func modelText(for message: String, includesTools: Bool) -> String {
        guard let request = request(in: message) else { return message }
        return includesTools ? "\(request.tool.instruction): \(request.text)" : request.text
    }
    
    private static func request(in message: String) -> (tool: ChatTool, text: String)? {
        let message = message.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard let tokenEnd = message.firstIndex(where: \.isWhitespace),
              let tool = allCases.first(where: { $0.token == message[..<tokenEnd].lowercased() }) else { return nil }
        
        return (tool, message[tokenEnd...].trimmingCharacters(in: .whitespacesAndNewlines))
    }
}
