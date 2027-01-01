import ScrechKit

struct PromptComposerView: View {
    @Environment(ChatAppModel.self) private var appModel
    
    @Binding var prompt: String
    @Binding var attachments: DraftAttachments
    @FocusState.Binding var isFocused: Bool
    let chat: ChatConfiguration
    let isResponding: Bool
    let isEnabled: Bool
    let textFieldAppearedAction: () -> Void
    let sendAction: () -> Void
    let stopAction: () -> Void
    let getModelsAction: () -> Void
    
    private var canSend: Bool {
        isEnabled && !isResponding && !hasUnsupportedImages &&
        (!attachments.isEmpty || !prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }
    
    /// The model can be changed after images were attached
    private var hasUnsupportedImages: Bool {
        !attachments.images.isEmpty && appModel.imageSupport(for: chat) != .ready
    }
    
    var body: some View {
        VStack(alignment: .leading) {
            if !attachments.isEmpty {
                DraftAttachmentsView($attachments)
                
                if hasUnsupportedImages {
                    Text("The selected model can't see images")
                        .caption()
                        .foregroundStyle(.red)
                        .padding(.horizontal, 6)
                }
            }
            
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
                AttachmentButton(attachments: $attachments, imageSupport: appModel.imageSupport(for: chat), isDisabled: !isEnabled)
                
                ComposerModelMenu(chat: chat, isDisabled: isResponding, getModelsAction: getModelsAction)
                
                if chat.supportsThinkingSwitch {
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
