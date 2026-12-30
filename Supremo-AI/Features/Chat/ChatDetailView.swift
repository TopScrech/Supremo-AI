import ScrechKit
import ChitChat

struct ChatDetailView: View {
    @Environment(ChatAppModel.self) private var appModel
    
    @Binding var selectedSettingsScreen: SettingsScreen
    @Binding var showAppSettings: Bool
    let chat: ChatConfiguration
    
    @FocusState private var isComposerFocused: Bool
    
    @State private var prompt = ""
    @State private var showSettings = false
    @State private var showModelInstall = false
    
    var body: some View {
        @Bindable var appModel = appModel
        
        VStack {
            Group {
                // One branch for empty and filled chats, so the first message doesn't replace the scroll view
                if !chat.messages.isEmpty || appModel.canRunChat(chat) {
                    ChatTranscriptView(chat, isComposerFocused: isComposerFocused)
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
            
            let stopAction = appModel.isGenerating ? appModel.stopGenerating : nil
            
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
            
            ChatComposer(
                prompt: $prompt,
                isResponding: $appModel.isGenerating,
                isFocused: $isComposerFocused,
                sendPrompt: sendPrompt,
                stopAction: stopAction
            )
            .animation(.default, value: appModel.isGenerating)
            .disabled(!appModel.canRunChat(chat))
            // Moves as a whole with the keyboard, otherwise the stop button appears below the text field
            .geometryGroup()
        }
        .navigationTitle(chat.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup {
                Button("Edit Chat", systemImage: "slider.horizontal.3") {
                    showSettings = true
                }
                
                Menu("More", systemImage: "ellipsis") {
                    Button("Install Model", systemImage: "arrow.down.circle") {
                        showModelInstall = true
                    }
                    
                    Button("Eject Model", systemImage: "eject", action: ejectModel)
                        .disabled(!appModel.isModelInitialized(for: chat))
                    
                    Divider()
                    
                    Button("Clear", systemImage: "eraser", role: .destructive) {
                        appModel.clearMessages(in: chat)
                    }
                    .disabled(chat.messages.isEmpty)
                }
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
    
    private func sendPrompt() {
        let text = prompt
        prompt = ""
        
        Task {
            await appModel.sendPrompt(text, useRAG: false)
        }
    }
    
    private func initializeModel() {
        Task {
            await appModel.initializeModel(for: chat)
            
            if appModel.isModelInitialized(for: chat) {
                await Task.yield()
                isComposerFocused = true
            }
        }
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
