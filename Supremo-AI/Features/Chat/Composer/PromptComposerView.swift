import ScrechKit

struct PromptComposerView: View {
    @Binding var prompt: String
    @FocusState.Binding var isFocused: Bool
    let chat: ChatConfiguration
    let isResponding: Bool
    let isEnabled: Bool
    let textFieldAppearedAction: () -> Void
    let sendAction: () -> Void
    let stopAction: () -> Void
    let getModelsAction: () -> Void
    
    private var canSend: Bool {
        isEnabled && !isResponding && !prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    var body: some View {
        VStack(alignment: .leading) {
            if isEnabled {
                TextField(chat.messages.isEmpty ? "Ask anything" : "Ask a follow-up", text: $prompt, axis: .vertical)
                    .lineLimit(1...8)
                    .textFieldStyle(.plain)
                    .focused($isFocused)
                    .padding(.horizontal, 6)
                    .padding(.top, 6)
                    // Focus set before the text field is on screen would be ignored
                    .task {
                        textFieldAppearedAction()
                    }
            }
            
            HStack {
                ComposerModelMenu(chat: chat, isDisabled: isResponding, getModelsAction: getModelsAction)
                
                if chat.settings.supportsThinkingSwitch {
                    ComposerThinkingButton(chat: chat, isDisabled: isResponding)
                }
                
                Spacer()
                
                // One button that changes, so nothing moves when a reply starts or ends
                Button(isResponding ? "Stop" : "Send", systemImage: isResponding ? "stop.circle.fill" : "arrow.up.circle.fill", action: isResponding ? stopAction : sendAction)
                    .buttonStyle(.plain)
                    .labelStyle(.iconOnly)
                    .title()
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(isResponding ? AnyShapeStyle(.red) : AnyShapeStyle(canSend ? .primary : .tertiary))
                    .contentTransition(.symbolEffect(.replace))
                    .disabled(!canSend && !isResponding)
                    .keyboardShortcut(.return, modifiers: .command)
            }
        }
        .padding(10)
#if os(visionOS)
        .background(.regularMaterial, in: .rect(cornerRadius: 24))
#else
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
#endif
        .contentShape(.rect(cornerRadius: 24))
    }
}
