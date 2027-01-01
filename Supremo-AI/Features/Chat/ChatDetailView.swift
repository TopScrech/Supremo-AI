import ScrechKit

struct ChatDetailView: View {
    @Environment(ChatAppModel.self) private var appModel
    
    @Binding var selectedSettingsScreen: SettingsScreen
    @Binding var showAppSettings: Bool
    let chat: ChatConfiguration
    
    @FocusState private var isComposerFocused: Bool
    
    @State private var prompt = ""
    @State private var attachments = DraftAttachments()
    @State private var showSettings = false
    @State private var showModelInstall = false
    @State private var isClearPresented = false
    @State private var editedMessageID: UUID?
    /// The chat whose text field gets focus once its model has loaded
    @State private var initializingChatID: UUID?
    
    var body: some View {
        Group {
            // One branch for empty and filled chats, so the first message doesn't replace the scroll view
            if !chat.messages.isEmpty || appModel.canRunChat(chat) {
                ChatTranscriptView(chat, editAction: startEditing)
            } else if !appModel.isModelReady(for: chat) {
                MissingModelView(chat: chat) {
                    showModelInstall = true
                } editAction: {
                    selectedSettingsScreen = .models
                    showAppSettings = true
                }
            } else if !appModel.isInferenceBackendAvailable {
                MissingInferenceBackend(chat) {
                    showModelInstall = true
                }
            } else {
                ModelInitializationView(
                    chat: chat,
                    state: appModel.modelInitializationState(for: chat),
                    message: appModel.modelInitializationMessages[chat.id],
                    progress: appModel.modelLoadProgress[chat.id],
                    initializeAction: initializeModel,
                    ejectAction: ejectModel
                ) {
                    showSettings = true
                }
            }
        }
#if !os(visionOS)
        .scrollDismissesKeyboard(.interactively)
#endif
        .contentShape(.rect)
        .onTapGesture {
            isComposerFocused = false
        }
        // Covers the empty states, which have nothing to scroll
        .gesture(
            DragGesture(minimumDistance: 20)
                .onEnded {
                    if $0.translation.height > 0 {
                        isComposerFocused = false
                    }
                }
        )
        // Floats over the transcript instead of pushing it up
        .overlay(alignment: .bottom) {
            if !matchingTools.isEmpty {
                ChatToolMenu(tools: matchingTools, chat: chat, selectAction: selectTool)
                    .frame(maxWidth: 760)
                    .padding(.horizontal)
                    .padding(.bottom, 8)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.snappy, value: matchingTools)
        // Unlike an inset, a bar fades the text that scrolls under it
        .safeAreaBar(edge: .bottom) {
            VStack {
                if appModel.isTestingAllModels {
                    Button("Stop all testing", systemImage: "stop.fill", role: .destructive, action: appModel.stopTestingAllModels)
#if !os(visionOS)
                        .buttonStyle(.glassProminent)
#endif
                }
                
                let loadProgress = appModel.modelLoadProgress[chat.id]
                let isInitializing = appModel.modelInitializationState(for: chat) == .initializing
                
                if !chat.messages.isEmpty && (isInitializing || loadProgress != nil) {
                    ModelInitializationProgressView(loadProgress)
                        .padding(.horizontal)
                } else if !chat.messages.isEmpty && !appModel.canRunChat(chat) {
                    ChatUnavailableActionsView(
                        isModelReady: appModel.isModelReady(for: chat),
                        isInferenceBackendAvailable: appModel.isInferenceBackendAvailable,
                        initializationState: appModel.modelInitializationState(for: chat),
                        initializationMessage: appModel.modelInitializationMessages[chat.id],
                        selectModelAction: selectModel,
                        installModelAction: {
                            showModelInstall = true
                        },
                        initializeAction: initializeModel
                    )
                }
                
                if let reason = chat.appleModel?.unavailabilityReason {
                    if !chat.messages.isEmpty {
                        Text(reason)
                            .footnote()
                            .secondary()
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }
                } else if chat.appleModel == .privateCloudCompute {
                    CloudQuotaView()
                        .padding(.horizontal)
                }
                
                if case .needsDownload(let model) = appModel.imageSupport(for: chat) {
                    ImageSupportDownloadView(model)
                        .frame(maxWidth: 760)
                }
                
                if editedMessageID != nil {
                    EditingMessageBar(cancelAction: cancelEditing)
                }
                
                PromptComposerView(
                    prompt: $prompt,
                    attachments: $attachments,
                    isFocused: $isComposerFocused,
                    chat: chat,
                    isResponding: appModel.isGenerating,
                    isEnabled: appModel.canRunChat(chat),
                    textFieldAppearedAction: focusAfterInitialization,
                    sendAction: sendPrompt,
                    stopAction: appModel.stopGenerating
                ) {
                    showModelInstall = true
                }
                .frame(maxWidth: 760)
                .padding(.horizontal)
                .padding(.bottom, 8)
            }
            // Moves as a whole with the keyboard
            .geometryGroup()
        }
        .navigationTitle(chat.title)
        .navigationBarTitleDisplayMode(.inline)
#if os(iOS)
        // Otherwise the title and the fade behind it disappear when scrolling down
        .toolbarMinimizationBehavior(.never, for: .navigationBar)
#endif
        .toolbar {
            ToolbarItemGroup {
                // Nothing to start over from in an empty chat
                if !chat.messages.isEmpty {
                    Button("New Chat", systemImage: "square.and.pencil", action: startNewChat)
                        .keyboardShortcut("n")
                }
                
                Button("Edit Chat", systemImage: "slider.horizontal.3") {
                    showSettings = true
                }
                
                // An empty menu would open to nothing
                if canEjectModel || !chat.messages.isEmpty {
                    Menu("More", systemImage: "ellipsis") {
                        if canEjectModel {
                            Button("Eject Model", systemImage: "eject", action: ejectModel)
                        }
                        
                        if !chat.messages.isEmpty {
                            Divider()
                            
                            Button("Clear", systemImage: "eraser", role: .destructive) {
                                isClearPresented = true
                            }
                        }
                    }
                }
            }
        }
        .alert("Clear this chat?", isPresented: $isClearPresented) {
            Button("Clear", role: .destructive) {
                cancelEditing()
                appModel.clearMessages(in: chat)
            }
        } message: {
            Text("This deletes every message in it")
        }
        .onChange(of: chat.id) {
            cancelEditing()
        }
        .onChange(of: appModel.modelInitializationState(for: chat)) { _, state in
            if state == .initializing {
                initializingChatID = chat.id
            }
        }
        .sheet($showSettings) {
            NavigationStack {
                ChatSettingsEditor(chat)
            }
        }
        .sheet($showModelInstall) {
            NavigationStack {
                ModelInstallView()
            }
        }
    }
    
    private var canEjectModel: Bool {
        chat.appleModel == nil && appModel.isModelInitialized(for: chat)
    }
    
    private var matchingTools: [ChatTool] {
        appModel.canRunChat(chat) ? ChatTool.matching(prompt) : []
    }
    
    private func selectTool(_ tool: ChatTool) {
        prompt = "\(tool.token) "
        isComposerFocused = true
    }
    
    private func startNewChat() {
        cancelEditing()
        appModel.createChat(withModelOf: chat)
        isComposerFocused = true
    }
    
    private func sendPrompt() {
        // A token still being typed is completed instead of being sent
        if let tool = matchingTools.first(where: { appModel.unavailabilityReason(of: $0, in: chat) == nil }) {
            selectTool(tool)
            return
        }
        
        let text = prompt
        let savedAttachments = appModel.savedAttachments(attachments)
        let replacedMessageID = editedMessageID
        prompt = ""
        attachments = DraftAttachments()
        editedMessageID = nil
        isComposerFocused = false
        
        Task {
            if let replacedMessageID {
                await appModel.resendPrompt(text, attachments: savedAttachments, replacing: replacedMessageID, in: chat)
            } else {
                await appModel.sendPrompt(text, attachments: savedAttachments, useRAG: false)
            }
        }
    }
    
    private func startEditing(_ message: ChatMessage) {
        prompt = message.text
        attachments = DraftAttachments(message.attachments)
        editedMessageID = message.id
        isComposerFocused = true
    }
    
    private func cancelEditing() {
        guard editedMessageID != nil else { return }
        prompt = ""
        attachments = DraftAttachments()
        editedMessageID = nil
    }
    
    private func initializeModel() {
        initializingChatID = chat.id
        
        Task {
            await appModel.initializeModel(for: chat)
        }
    }
    
    private func focusAfterInitialization() {
        guard initializingChatID == chat.id, !appModel.isTestingAllModels else { return }
        initializingChatID = nil
        isComposerFocused = true
    }
    
    private func selectModel() {
        selectedSettingsScreen = .models
        showAppSettings = true
    }
    
    private func ejectModel() {
        Task {
            await appModel.ejectModel(for: chat)
        }
    }
}
