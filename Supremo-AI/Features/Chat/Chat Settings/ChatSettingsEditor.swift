import ScrechKit

struct ChatSettingsEditor: View {
    @Environment(ChatAppModel.self) private var appModel
    @Environment(\.dismiss) private var dismiss
    
    private let originalTitle: String
    @State private var draft: ChatConfiguration
    
    init(_ chat: ChatConfiguration) {
        originalTitle = chat.title
        _draft = State(initialValue: chat)
    }
    
    var body: some View {
        Form {
            Section {
                LabeledContent("Chat name") {
                    TextField("Title", text: $draft.title)
                        .multilineTextAlignment(.trailing)
                }
                
                ChatModelPicker($draft)
            }
            
            Section("System Prompt") {
                TextField("How the model should behave", text: $draft.settings.prompt.systemPrompt, axis: .vertical)
                    .lineLimit(2...6)
            }
            
            Section("Replies") {
                SettingSlider("Creativity", value: $draft.settings.sampling.temperature, in: 0...(draft.appleModel == nil ? 2 : 1))
                
                Toggle("Remember earlier messages", isOn: $draft.settings.includesChatHistory)
                
                if draft.supportsThinkingSwitch {
                    Toggle("Think before answering", isOn: $draft.settings.isThinkingEnabled)
                }
            }
            
            if appModel.supportsTools(draft) {
                Section {
                    Toggle("Apple Maps", isOn: $draft.settings.isMapsEnabled)
                } header: {
                    Text("Tools")
                } footer: {
                    Text("Lets the model find places and show them on a map. Searches are sent to Apple")
                }
            }
            
            DocumentsView($draft)
            
            Section {
                NavigationLink {
                    AdvancedChatSettings($draft)
                } label: {
                    Label("Advanced", systemImage: "slider.horizontal.3")
                }
            }
        }
        .scrollIndicators(.never)
        .navigationTitle("Chat Settings")
        .toolbarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel", systemImage: "xmark") {
                    dismiss()
                }
            }
            
            ToolbarItem(placement: .confirmationAction) {
                Button("Save", systemImage: "checkmark") {
                    appModel.updateChat(draft)
                    
                    if draft.title != originalTitle {
                        appModel.renameChat(draft, title: draft.title)
                    }
                    
                    dismiss()
                }
            }
        }
    }
}

#Preview {
    NavigationStack {
        ChatSettingsEditor(.sample)
    }
    .environment(ChatAppModel())
}
