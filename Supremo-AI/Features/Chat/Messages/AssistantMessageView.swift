import ScrechKit

struct AssistantMessageView: View {
    let message: ChatMessage
    let isResponding: Bool
    let regenerateAction: (() -> Void)?
    
    var body: some View {
        let reply = AssistantReply(message.text, isStreaming: isResponding)
        
        let searches = message.mapSearches ?? []
        let isSearching = isResponding && searches.last.map { $0.places == nil } == true && message.text.isEmpty
        
        VStack(alignment: .leading, spacing: 12) {
            ForEach(searches) { search in
                MapSearchView(search, isSearching: isSearching && search.id == searches.last?.id)
            }
            
            if let reasoning = reply.reasoning {
                let isThinking = isResponding && reply.answer.isEmpty
                
                ChatDisclosureRow(
                    isThinking ? "Thinking" : message.reasoningSummary,
                    systemImage: "brain",
                    text: reasoning,
                    isActive: isThinking
                )
            } else if reply.answer.isEmpty && isResponding && !isSearching {
                TypingIndicatorView()
            }
            
            if !reply.answer.isEmpty {
                MarkdownView(reply.answer, isStreaming: isResponding)
            }
            
            if !isResponding {
                HStack(spacing: 18) {
                    if !message.text.isEmpty {
                        CopyButton(reply.answer.isEmpty ? message.text : reply.answer)
                    }
                    
                    if let regenerateAction {
                        Button("Regenerate", systemImage: "arrow.clockwise", action: regenerateAction)
                            .buttonStyle(.plain)
                            .labelStyle(.iconOnly)
                    }
                }
                .caption()
                .secondary()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview {
    AssistantMessageView(
        message: ChatMessage(role: .assistant, text: "<think>Simple enough</think>Here is **the answer**"),
        isResponding: false
    ) {}
        .scenePadding()
}
