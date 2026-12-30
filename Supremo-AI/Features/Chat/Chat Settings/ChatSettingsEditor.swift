import ScrechKit

struct ChatSettingsEditor: View {
    @Environment(ChatAppModel.self) private var appModel
    @Environment(\.dismiss) private var dismiss
    
    @State private var draft: ChatConfiguration
    
    init(_ chat: ChatConfiguration) {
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
                SettingSlider("Creativity", value: $draft.settings.sampling.temperature, in: 0...2)
                
                Toggle("Remember earlier messages", isOn: $draft.settings.includesChatHistory)
                
                Picker("Chat Style", selection: $draft.settings.style) {
                    ForEach(ChatStyle.allCases) {
                        Text($0.label)
                            .tag($0)
                    }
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
