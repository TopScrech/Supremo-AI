import SwiftUI

struct AdvancedChatSettings: View {
    @Binding private var chat: ChatConfiguration
    
    init(_ chat: Binding<ChatConfiguration>) {
        _chat = chat
    }
    
    var body: some View {
        Form {
            // Apple's models take care of these themselves
            if chat.appleModel == nil {
                Section("Prompt Format") {
                    TemplatePicker($chat)
                    
                    TextField("Prompt format", text: $chat.settings.prompt.promptFormat, axis: .vertical)
                        .lineLimit(3...8)
                    
                    TextField("Stop words, separated by commas", text: $chat.settings.prompt.reversePrompt)
                }
                
                Section("Sampling") {
                    Stepper("Top K \(chat.settings.sampling.topK)", value: $chat.settings.sampling.topK, in: 0...200)
                    
                    SettingSlider("Top P", value: $chat.settings.sampling.topP, in: 0...1)
                }
            }
            
            Section {
                Stepper("Max output tokens \(chat.settings.prediction.maxOutputTokens)", value: $chat.settings.prediction.maxOutputTokens, in: 64...8192, step: 64)
                
                if chat.appleModel == nil {
                    Stepper("Context \(chat.settings.prediction.contextLength)", value: $chat.settings.prediction.contextLength, in: 512...131072, step: 512)
                    Stepper("Batch \(chat.settings.prediction.batchSize)", value: $chat.settings.prediction.batchSize, in: 32...4096, step: 32)
                }
            } header: {
                Text("Limits")
            } footer: {
                if chat.appleModel == nil {
                    Text("Changing context or batch reloads the model")
                }
            }
            
            Section("Info") {
                LabeledContent("Created", value: chat.createdAt, format: .dateTime)
                LabeledContent("Updated", value: chat.updatedAt, format: .dateTime)
            }
        }
        .scrollIndicators(.never)
        .navigationTitle("Advanced")
        .toolbarTitleDisplayMode(.inline)
    }
}
