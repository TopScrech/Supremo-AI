import Foundation
import FoundationModels
import OSLog

/// Runs chats on Apple's on-device model or on Private Cloud Compute
struct AppleInferenceEngine: LocalInferenceEngine {
    let isAvailable = true
    /// Reasoning counts as output and often takes 3000 tokens, a reply that runs out during it fails without an answer
    private static let thinkingTokenAllowance = 8192
    private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "AI-Chats", category: "AppleInferenceEngine")
    
    /// The system loads its models itself
    func prepare(chat: ChatConfiguration, onLoadProgress: @escaping @Sendable (Double) -> Void) async throws {
        _ = try availableModel(for: chat)
    }
    
    func eject(chat: ChatConfiguration) async {}
    
    func response(for prompt: String, chat: ChatConfiguration, context: [RAGDocument]) async throws -> String {
        let model = try availableModel(for: chat)
        var response = ""
        
        try await writeReply(to: [PromptMessage(text: context.addingContext(to: prompt))], model: model, chat: chat) {
            response = $0
        }
        
        return response
    }
    
    func responseStream(for prompt: String, chat: ChatConfiguration, context: [RAGDocument], searchMaps: MapSearchHandler?) async throws -> AsyncThrowingStream<String, Error> {
        let model = try availableModel(for: chat)
        let messages = conversation(endingWith: prompt, chat: chat, context: context)
        let tools = searchMaps.map { [AppleMapTool(search: $0)] } ?? []
        
        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await writeReply(to: messages, model: model, chat: chat, tools: tools) {
                        continuation.yield($0)
                    }
                    
                    continuation.finish()
                } catch {
                    // A stopped reply keeps the text it already has
                    continuation.finish(throwing: Task.isCancelled ? nil : error)
                }
            }
            
            continuation.onTermination = { @Sendable _ in
                task.cancel()
            }
        }
    }
    
    func title(for message: String, chat: ChatConfiguration) async throws -> String? {
        // Names don't need the larger model, so they are kept out of its daily limit when possible
        let model = AppleModel.onDevice.isAvailable ? .onDevice : try availableModel(for: chat)
        let session = LanguageModelSession(model: model.languageModel, instructions: ChatTitleFormatter.instructions)
        let options = GenerationOptions(samplingMode: nil, temperature: 0.3, maximumResponseTokens: 32)
        let response = try await session.respond(to: ChatTitleFormatter.prompt(for: message), options: options)
        
        return ChatTitleFormatter.cleaned(response.content)
    }
    
    private func availableModel(for chat: ChatConfiguration) throws -> AppleModel {
        guard let model = chat.appleModel else {
            throw InferenceEngineError.backendUnavailable
        }
        
        if let reason = model.unavailabilityReason {
            throw AppleInferenceError.unavailable(reason)
        }
        
        return model
    }
    
    /// Passes on the whole reply each time it grows, leaving out the oldest messages when the conversation is too long
    private func writeReply(to conversation: [PromptMessage], model: AppleModel, chat: ChatConfiguration, tools: [AppleMapTool] = [], update: (String) -> Void) async throws {
        let isThinking = model.supportsReasoning && chat.settings.isThinkingEnabled
        let maximumTokens = chat.settings.prediction.maxOutputTokens + (isThinking ? Self.thinkingTokenAllowance : 0)
        
        let options = GenerationOptions(
            samplingMode: nil,
            temperature: min(max(chat.settings.sampling.temperature, 0), 1),
            maximumResponseTokens: maximumTokens
        )
        
        var messages = conversation
        
        if model == .onDevice {
            messages = try await fittingMessages(conversation, replyTokens: maximumTokens, chat: chat, tools: tools)
        }
        
        while let prompt = messages.last {
            var hasOutput = false
            
            do {
                let session = LanguageModelSession(model: model.languageModel, tools: tools, transcript: transcript(of: messages.dropLast(), chat: chat, tools: tools))
                let stream = session.streamResponse(to: self.prompt(for: prompt), options: options, contextOptions: ContextOptions(reasoningLevel: isThinking ? .moderate : nil))
                
                for try await snapshot in stream {
                    try Task.checkCancellation()
                    let reply = replyText(snapshot.content, entries: snapshot.transcriptEntries)
                    hasOutput = hasOutput || !reply.isEmpty
                    update(reply)
                }
                
                return
            } catch LanguageModelError.contextSizeExceeded where !hasOutput && messages.count > 1 {
                logger.info("Conversation is too long, retrying without its oldest messages. messages=\(messages.count)")
                // Turns alternate, so an even count keeps the user's message first
                messages.removeFirst(max(2, messages.count / 4 * 2))
            }
        }
    }
    
    /// The on-device model has a small context that the reply has to fit in too
    private func fittingMessages(_ conversation: [PromptMessage], replyTokens: Int, chat: ChatConfiguration, tools: [AppleMapTool]) async throws -> [PromptMessage] {
        let model = SystemLanguageModel.default
        let availableTokens = model.contextSize - min(replyTokens, model.contextSize / 2)
        var messages = conversation
        
        while messages.count > 1 {
            try Task.checkCancellation()
            
            // Without a count the model still reports a conversation that is too long
            guard let count = try? await model.tokenCount(for: transcript(of: messages[...], chat: chat, tools: tools)),
                  count > availableTokens else { break }
            
            // Counting is slow, so enough is left out at once by the share that doesn't fit
            let characterCount = messages.reduce(0) { $0 + $1.text.count }
            var excessCharacters = characterCount * (count - availableTokens) / count
            
            repeat {
                excessCharacters -= messages.prefix(2).reduce(0) { $0 + $1.text.count }
                messages.removeFirst(2)
            } while messages.count > 1 && excessCharacters > 0
        }
        
        return messages
    }
    
    private func transcript(of messages: ArraySlice<PromptMessage>, chat: ChatConfiguration, tools: [AppleMapTool]) -> Transcript {
        var systemPrompt = chat.settings.prompt.systemPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        
        if !tools.isEmpty {
            systemPrompt += (systemPrompt.isEmpty ? "" : "\n\n") + AppleMapTool.instructions
        }
        
        var entries: [Transcript.Entry] = []
        
        if !systemPrompt.isEmpty {
            entries.append(.instructions(.init(segments: [textSegment(systemPrompt)], toolDefinitions: tools.map { Transcript.ToolDefinition(tool: $0) })))
        }
        
        for message in messages {
            // Without the tool, earlier calls would refer to something the model doesn't know
            if !tools.isEmpty {
                entries += message.mapSearches.flatMap(mapEntries)
            }
            
            // A reply can consist of only a map
            guard !message.text.isEmpty || !message.imageURLs.isEmpty else { continue }
            
            let segments = [textSegment(message.text)] + message.imageURLs.map(imageSegment)
            entries.append(message.isReply ? .response(.init(assetIDs: [], segments: segments)) : .prompt(.init(segments: segments)))
        }
        
        return Transcript(entries: entries)
    }
    
    private func mapEntries(for search: MapSearch) -> [Transcript.Entry] {
        let id = search.id.uuidString
        let arguments = AppleMapTool.Arguments(search.request)
        let call = Transcript.ToolCall(id: id, toolName: MapTool.name, arguments: arguments.generatedContent)
        let output = Transcript.ToolOutput(id: id, toolName: MapTool.name, segments: [textSegment(MapTool.resultText(for: search, isNew: false))])
        
        return [.toolCalls(.init([call])), .toolOutput(output)]
    }
    
    private func prompt(for message: PromptMessage) -> Prompt {
        Prompt {
            message.text
            
            for url in message.imageURLs {
                Attachment(imageURL: url)
            }
        }
    }
    
    private func imageSegment(_ url: URL) -> Transcript.Segment {
        .attachment(.init(content: .image(.init(imageURL: url))))
    }
    
    private func textSegment(_ text: String) -> Transcript.Segment {
        .text(.init(content: text))
    }
    
    /// Marks reasoning with the tags that chats already recognize
    private func replyText(_ content: String, entries: ArraySlice<Transcript.Entry>) -> String {
        let reasoning = entries
            .compactMap { entry -> String? in
                guard case .reasoning(let reasoning) = entry else { return nil }
                return text(of: reasoning.segments)
            }
            .joined(separator: "\n\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard !reasoning.isEmpty else { return content }
        return content.isEmpty ? "<think>\n\(reasoning)" : "<think>\n\(reasoning)\n</think>\n\n\(content)"
    }
    
    private func text(of segments: [Transcript.Segment]) -> String {
        segments
            .compactMap { segment -> String? in
                guard case .text(let text) = segment else { return nil }
                return text.content
            }
            .joined()
    }
    
    /// The conversation so far, ending with the prompt that needs a reply
    private func conversation(endingWith prompt: String, chat: ChatConfiguration, context: [RAGDocument]) -> [PromptMessage] {
        // The last message is needed even without the history, as it can have attachments
        let sentMessages = chat.settings.includesChatHistory ? chat.messages : chat.messages.last { $0.role == .user }.map { [$0] } ?? []
        let includesImages = chat.appleModel?.supportsImages == true
        let history = sentMessages.compactMap { promptMessage(for: $0, includesTools: chat.settings.isMapsEnabled, includesImages: includesImages) }
        var messages = PromptMessage.alternating(history)
        
        guard let last = messages.last, !last.isReply else {
            return [PromptMessage(text: context.addingContext(to: ChatTool.modelText(for: prompt, includesTools: chat.settings.isMapsEnabled)))]
        }
        
        messages[messages.count - 1].text = context.addingContext(to: last.text)
        return messages
    }
    
    private func promptMessage(for message: ChatMessage, includesTools: Bool, includesImages: Bool) -> PromptMessage? {
        let text: String
        
        switch message.role {
        case .user:
            text = message.modelText(includesTools: includesTools)
        case .assistant:
            text = AssistantReply(message.targetText ?? message.text).answer
        case .system, .rag:
            return nil
        }
        
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let mapSearches = message.mapSearches ?? []
        let imageURLs = includesImages ? message.imageURLs : []
        guard !trimmedText.isEmpty || !mapSearches.isEmpty || !imageURLs.isEmpty else { return nil }
        return PromptMessage(isReply: message.role == .assistant, text: trimmedText, mapSearches: mapSearches, imageURLs: imageURLs)
    }
}
