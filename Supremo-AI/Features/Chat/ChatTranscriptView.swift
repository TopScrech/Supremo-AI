import ScrechKit

struct ChatTranscriptView: View {
    @Environment(ChatAppModel.self) private var appModel
    
    private static let messagesID = "messages"
    private static let pageSize = 20
    
    private let chat: ChatConfiguration
    private let editAction: (ChatMessage) -> Void
    
    @State private var shownCount = Self.pageSize
    @State private var overflows = false
    @State private var isNearBottom = true
    /// Turned off when scrolling up, so a reply can be read while it's still being written
    @State private var isFollowing = true
    
    init(_ chat: ChatConfiguration, editAction: @escaping (ChatMessage) -> Void) {
        self.chat = chat
        self.editAction = editAction
    }
    
    var body: some View {
        let messages = visibleMessages
        
        ScrollViewReader { proxy in
            ScrollView {
                ChatMessageList(
                    messages: Array(messages.suffix(shownCount)),
                    hasEarlierMessages: messages.count > shownCount,
                    isGenerating: appModel.isGenerating,
                    canResend: !appModel.isGenerating && appModel.canRunChat(chat),
                    showEarlierAction: {
                        showEarlier(proxy)
                    },
                    editAction: editAction,
                    regenerateAction: regenerate
                )
                .id(Self.messagesID)
            }
            .defaultScrollAnchor(.top, for: .alignment)
            .defaultScrollAnchor(.bottom, for: .initialOffset)
#if !os(visionOS)
            .scrollEdgeEffectStyle(.soft, for: .all)
#endif
            .scrollDisabled(chat.messages.isEmpty)
            // The same scroll view stays in place once the first message arrives, swapping it in then left it with a stale top inset that shifted the transcript later
            .overlay {
                if chat.messages.isEmpty {
                    ContentUnavailableView("Start a Conversation", systemImage: "text.bubble", description: Text(privacyDescription))
                }
            }
            .overlay(alignment: .bottom) {
                if !isNearBottom && !isFollowing {
                    ScrollToBottomButton {
                        isFollowing = true
                        withAnimation {
                            follow(proxy)
                        }
                    }
                    .padding(.bottom, 8)
                    .transition(.opacity)
                }
            }
            .animation(.default, value: isNearBottom)
            .onScrollGeometryChange(for: CGFloat.self, of: overflow) { _, newValue in
                overflows = newValue > 0
                follow(proxy)
            }
            .onScrollGeometryChange(for: Bool.self, of: isAtBottom) { _, newValue in
                isNearBottom = newValue
            }
            .onScrollPhaseChange { oldPhase, newPhase, context in
                if newPhase == .interacting {
                    isFollowing = false
                } else if newPhase == .idle, oldPhase != .idle {
                    isFollowing = isFollowing || isAtBottom(context.geometry)
                }
            }
            .onChange(of: chat.id) {
                shownCount = Self.pageSize
                isFollowing = true
                follow(proxy)
            }
            .onChange(of: chat.messages.count) {
                isFollowing = true
                follow(proxy)
            }
        }
    }
    
    private var privacyDescription: String {
        if chat.appleModel == .privateCloudCompute {
            return "Messages are processed on Apple servers with Private Cloud Compute"
        }
        
        return chat.settings.isMapsEnabled && appModel.supportsTools(chat) ? "Everything except map searches stays on this device" : "Everything stays on this device"
    }
    
    /// Leaves out replies that were stopped before any text arrived
    private var visibleMessages: [ChatMessage] {
        chat.messages.filter {
            $0.role != .assistant ||
            !($0.targetText ?? $0.text).isEmpty ||
            $0.mapSearches?.isEmpty == false ||
            (appModel.isGenerating && $0.id == chat.messages.last?.id)
        }
    }
    
    /// How much of the messages doesn't fit on the screen, which also changes with the keyboard
    private func overflow(_ geometry: ScrollGeometry) -> CGFloat {
        let insets = geometry.contentInsets.top + geometry.contentInsets.bottom
        return max(0, geometry.contentSize.height + insets - geometry.containerSize.height)
    }
    
    private func isAtBottom(_ geometry: ScrollGeometry) -> Bool {
        let bottom = geometry.contentSize.height + geometry.contentInsets.bottom
        let visibleBottom = geometry.contentOffset.y + geometry.containerSize.height
        return bottom - visibleBottom < 60
    }
    
    private func regenerate() {
        guard let message = chat.messages.last(where: { $0.role == .user }) else { return }
        
        Task {
            await appModel.resendPrompt(message.text, attachments: message.attachments, replacing: message.id, in: chat)
        }
    }
    
    private func showEarlier(_ proxy: ScrollViewProxy) {
        let firstShown = visibleMessages.suffix(shownCount).first
        isFollowing = false
        shownCount += Self.pageSize
        
        // Keeps the message that was at the top in place
        Task {
            await Task.yield()
            proxy.scrollTo(firstShown?.id, anchor: .top)
        }
    }
    
    private func follow(_ proxy: ScrollViewProxy) {
        guard isFollowing, overflows else { return }
        proxy.scrollTo(Self.messagesID, anchor: .bottom)
    }
}
