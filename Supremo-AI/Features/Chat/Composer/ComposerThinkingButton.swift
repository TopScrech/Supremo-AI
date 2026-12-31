import ScrechKit

struct ComposerThinkingButton: View {
    @Environment(ChatAppModel.self) private var appModel
    
    let chat: ChatConfiguration
    let isDisabled: Bool
    
    private var isOn: Bool {
        chat.settings.isThinkingEnabled
    }
    
    var body: some View {
        Button("Thinking", systemImage: "brain", action: toggle)
            .buttonStyle(.plain)
            .labelStyle(.iconOnly)
            .subheadline()
            .foregroundStyle(isOn ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
            .padding(6)
            .background(isOn ? AnyShapeStyle(.tint.quaternary) : AnyShapeStyle(.clear), in: .circle)
            .contentShape(.circle)
            .disabled(isDisabled || appModel.modelInitializationState(for: chat) == .initializing)
            .accessibilityValue(isOn ? "On" : "Off")
    }
    
    private func toggle() {
        var updated = chat
        updated.settings.isThinkingEnabled.toggle()
        appModel.updateChat(updated)
    }
}
