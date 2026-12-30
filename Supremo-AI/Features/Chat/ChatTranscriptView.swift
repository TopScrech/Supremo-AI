import SwiftUI

struct ChatTranscriptView: View {
    @Environment(ChatAppModel.self) private var appModel
    
    private let chat: ChatConfiguration
    private let isComposerFocused: Bool
    
    @State private var overflows = false
    
    init(_ chat: ChatConfiguration, isComposerFocused: Bool) {
        self.chat = chat
        self.isComposerFocused = isComposerFocused
    }
    
    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading) {
                    ForEach(visibleMessages) {
                        MessageBubble(message: $0, style: chat.settings.style, showTokenCount: !appModel.isGenerating)
                            .id($0.id)
                    }
                }
                .padding()
            }
#if !os(visionOS)
            .scrollEdgeEffectStyle(.soft, for: .top)
#endif
            .scrollDisabled(chat.messages.isEmpty)
            // The same scroll view stays in place once the first message arrives, swapping it in then left it with a stale top inset that shifted the transcript later
            .overlay {
                if chat.messages.isEmpty {
                    ContentUnavailableView("Start a Conversation", systemImage: "text.bubble", description: Text(chat.modelName))
                }
            }
            .onScrollGeometryChange(for: Bool.self) {
                $0.contentSize.height + $0.contentInsets.top + $0.contentInsets.bottom > $0.containerSize.height
            } action: { _, newValue in
                overflows = newValue
                
                if newValue {
                    scrollToBottom(proxy)
                }
            }
            .onChange(of: chat.messages.count) {
                scrollToBottom(proxy)
            }
            .onChange(of: chat.messages.last?.text) {
                scrollToBottom(proxy)
            }
            .onChange(of: isComposerFocused) {
                scrollToBottomAfterLayout(proxy)
            }
        }
    }
    
    /// Leaves out replies that were stopped before any text arrived
    private var visibleMessages: [ChatMessage] {
        chat.messages.filter {
            $0.role != .assistant ||
            !($0.targetText ?? $0.text).isEmpty ||
            (appModel.isGenerating && $0.id == chat.messages.last?.id)
        }
    }
    
    private func scrollToBottom(_ proxy: ScrollViewProxy) {
        guard overflows, let lastMessage = visibleMessages.last else { return }
        proxy.scrollTo(lastMessage.id, anchor: .bottom)
    }
    
    private func scrollToBottomAfterLayout(_ proxy: ScrollViewProxy) {
        guard isComposerFocused else { return }
        
        Task {
            await Task.yield()
            withAnimation {
                scrollToBottom(proxy)
            }
            
            try? await Task.sleep(for: .milliseconds(250))
            withAnimation {
                scrollToBottom(proxy)
            }
        }
    }
}
