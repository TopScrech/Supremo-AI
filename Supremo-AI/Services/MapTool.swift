import Foundation

/// Lets a model search Apple Maps, by describing the tool in the system prompt and reading calls from its replies
nonisolated enum MapTool {
    static let name = "show_map"
    
    static let instructions = """
    You can use a tool named \(name). It searches Apple Maps and shows the user a map with the places it finds. \
    Use it for every question about where something is, places to visit, eat, shop or stay at, and maps. \
    You can't answer those yourself. To use it, reply with only the call, without asking first.
    
    User: Which museums are there in Vienna?
    You: <tool_call>
    {"name": "\(name)", "arguments": {"query": "museums", "near": "Vienna"}}
    </tool_call>
    
    User: Where is Big Ben?
    You: <tool_call>
    {"name": "\(name)", "arguments": {"query": "Big Ben"}}
    </tool_call>
    
    User: Find a pharmacy near me
    You: <tool_call>
    {"name": "\(name)", "arguments": {"query": "pharmacy", "near": "\(MapSearchRequest.userLocation)"}}
    </tool_call>
    
    The app finds the user's location itself, so never ask where they are before a call. \
    After a call you get the places as a tool response. Then answer in a few words and never make up places. \
    Reply to everything else normally, without the tool
    """
    
    /// Models trained on another format often write their own markers instead of the requested ones
    private static let callMarkers = ["<tool_call>", "<|tool_call>", "<|tool_call_start|>", "[TOOL_CALLS]", "<|python_tag|>", "to=functions.\(name)"]
    private static let closingMarkers = ["</tool_call>", "<tool_call|>", "<|tool_call_end|>"]
    
    // MARK: - Prompt
    
    static func callText(for request: MapSearchRequest) -> String {
        var arguments = ["query": request.query]
        arguments["near"] = request.near
        
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let json = (try? encoder.encode(arguments)).map { String(decoding: $0, as: UTF8.self) } ?? "{}"
        
        return """
        <tool_call>
        {"name": "\(name)", "arguments": \(json)}
        </tool_call>
        """
    }
    
    static func responseText(for search: MapSearch, isNew: Bool) -> String {
        "<tool_response>\n\(resultText(for: search, isNew: isNew))\n</tool_response>"
    }
    
    /// Models repeat an address whenever they get one, so a new result leaves it out when the chat shows it under the map.
    /// Later messages include it, for questions about the place
    static func resultText(for search: MapSearch, isNew: Bool) -> String {
        switch search.locationState {
        case .denied:
            return "The user's location isn't shared with the app. Ask which city or area to search in"
        case .unavailable:
            return "The user's location couldn't be found. Ask which city or area to search in"
        case .requested, nil:
            break
        }
        
        guard let places = search.places else { return "The search failed, Apple Maps could not be reached" }
        
        guard !places.isEmpty else {
            return search.request.isNearUser ? "No places found, even far away from the user" : "No places found"
        }
        
        let list = places.enumerated().map { index, place in
            let address = place.address.map { " (\($0))" } ?? ""
            let distance = place.distanceText.map { ", \($0) away" } ?? ""
            return "\(index + 1). \(place.name)\(address)\(distance)"
        }
        
        if isNew, places.count == 1, let place = places.first {
            let city = place.city.flatMap { $0.isEmpty ? nil : " in \($0)" } ?? ""
            let distance = place.distanceText.map { ", \($0) away" } ?? ""
            
            return """
            The user now sees a map with \(place.name)\(city)\(distance). Its full address is shown under the map. \
            Reply with one short sentence. If the user asked for the address, say it is shown under the map
            """
        }
        
        let order = search.request.isNearUser ? ", closest to the user first" : ""
        return "The user now sees a map with these places\(order):\n" + list.joined(separator: "\n")
    }
    
    // MARK: - Reply
    
    /// The search a finished reply asks for
    static func request(in reply: String) -> MapSearchRequest? {
        let parsedReply = AssistantReply(reply)
        
        // Small models sometimes forget to finish their reasoning before a call
        let text = parsedReply.answer.isEmpty ? parsedReply.reasoning ?? "" : parsedReply.answer
        return callStart(in: text).flatMap { request(fromCall: text[$0...]) }
    }
    
    /// The search a reply asks for once its call is closed, so nothing written after it has to be waited for
    static func closedRequest(in partialReply: String) -> MapSearchRequest? {
        let answer = AssistantReply(partialReply).answer
        
        guard let start = callStart(in: answer),
              closingMarkers.contains(where: answer[start...].contains) else { return nil }
        
        return request(fromCall: answer[start...])
    }
    
    /// A reply without its tool call, or the beginning of what could still become one
    static func visibleText(of reply: String, isStreaming: Bool) -> String {
        let start = answerStart(in: reply)
        let answer = reply[start...]
        
        if let callStart = callStart(in: answer) {
            return String(reply[..<callStart])
        }
        
        guard isStreaming else { return reply }
        
        if answer.drop(while: \.isWhitespace).first == "{" {
            return String(reply[..<start])
        }
        
        let partialMarkerLength = callMarkers
            .flatMap { marker in (1..<marker.count).filter { answer.hasSuffix(marker.prefix($0)) } }
            .max() ?? 0
        
        return String(reply.dropLast(partialMarkerLength))
    }
    
    private static func answerStart(in reply: String) -> String.Index {
        let closing = ["</think>", "<channel|>"]
            .compactMap { reply.range(of: $0, options: .backwards)?.upperBound }
            .max()
        
        if let closing {
            return closing
        }
        
        let isReasoning = ["<think>", "<|channel>"].contains(where: reply.contains)
        return isReasoning ? reply.endIndex : reply.startIndex
    }
    
    private static func callStart(in text: some StringProtocol) -> String.Index? {
        if let marker = callMarkers.compactMap({ text.range(of: $0)?.lowerBound }).min() {
            return marker
        }
        
        // Llama writes calls as plain JSON or Python, sometimes in a code block
        let plainCall = #/\s*(?:```\w*\s*)?(?:\{\s*"(?:name|type|function)"|\[?\s*(?:call:)?show_map\s*[({])/#
        guard text.contains(name), String(text).prefixMatch(of: plainCall) != nil else { return nil }
        return text.startIndex
    }
    
    private static func request(fromCall call: Substring) -> MapSearchRequest? {
        // Only the first call is read, the model can make another one after seeing its results
        let end = closingMarkers.compactMap { call.range(of: $0)?.lowerBound }.min() ?? call.endIndex
        let call = String(call[..<end])
        
        guard call.contains(name) else { return nil }
        let arguments = jsonArguments(in: call)
        
        guard let query = arguments?["query"] as? String ?? value(of: "query", in: call) else { return nil }
        
        let near = arguments == nil ? value(of: "near", in: call) : arguments?["near"] as? String
        return MapSearchRequest(cleaning: query, near: near)
    }
    
    private static func jsonArguments(in call: String) -> [String: Any]? {
        guard let start = call.firstIndex(of: "{"), let end = call.lastIndex(of: "}"), start < end,
              let object = try? JSONSerialization.jsonObject(with: Data(call[start...end].utf8)) as? [String: Any] else { return nil }
        
        return object["arguments"] as? [String: Any] ?? object["parameters"] as? [String: Any] ?? object
    }
    
    /// Reads an argument from formats that aren't valid JSON, such as XML, Python and Gemma's own
    private static func value(of argument: String, in call: String) -> String? {
        let patterns = [
            #"<parameter=\#(argument)>(.*?)</parameter>"#,
            #"\b\#(argument)["']?\s*[:=]\s*<\|"\|>(.*?)<\|"\|>"#,
            #"\b\#(argument)["']?\s*[:=]\s*"((?:[^"\\]|\\.)*)""#,
            #"\b\#(argument)["']?\s*[:=]\s*'((?:[^'\\]|\\.)*)'"#
        ]
        
        for pattern in patterns {
            guard let regex = try? Regex(pattern, as: (Substring, Substring).self).dotMatchesNewlines(),
                  let match = call.firstMatch(of: regex) else { continue }
            
            return String(match.output.1).replacing("\\\"", with: "\"").replacing("\\'", with: "'")
        }
        
        return nil
    }
}
