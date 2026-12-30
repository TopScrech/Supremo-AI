import ScrechKit

struct ComposerModelMenu: View {
    @Environment(ChatAppModel.self) private var appModel
    
    let chat: ChatConfiguration
    let isDisabled: Bool
    let getModelsAction: () -> Void
    
    private var models: [ModelFile] {
        appModel.modelFiles
            .filter(\.isRunnableChatModel)
            .sorted {
                $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending
            }
    }
    
    var body: some View {
        Menu {
            Section {
                ForEach(models) { model in
                    Button {
                        select(model)
                    } label: {
                        if model.id == chat.modelFileID {
                            Label(model.displayName, systemImage: "checkmark")
                        } else {
                            Text(model.displayName)
                        }
                        
                        Text(model.quantization)
                    }
                }
            }
            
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
