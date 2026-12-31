import ScrechKit

struct ComposerModelMenu: View {
    @Environment(ChatAppModel.self) private var appModel
    
    let chat: ChatConfiguration
    let isDisabled: Bool
    let getModelsAction: () -> Void
    
    var body: some View {
        Menu {
            ComposerModelMenuSection(models: appModel.appleModels, selectedID: chat.modelFileID, selectAction: select)
            
            ComposerModelMenuSection(models: appModel.localChatModels, selectedID: chat.modelFileID, selectAction: select)
            
            Button("Get Models", systemImage: "arrow.down.circle", action: getModelsAction)
        } label: {
            HStack {
                Text(appModel.isModelReady(for: chat) ? chat.modelName : "Choose a model")
                    .lineLimit(1)
                
                Image(systemName: "chevron.down")
                    .caption2()
            }
            .subheadline()
            .secondary()
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 6)
        .disabled(isDisabled || appModel.modelInitializationState(for: chat) == .initializing)
        .accessibilityLabel("Model")
    }
    
    private func select(_ model: ModelFile) {
        guard model.id != chat.modelFileID else { return }
        
        Task {
            await appModel.switchModel(to: model, in: chat)
        }
    }
}
