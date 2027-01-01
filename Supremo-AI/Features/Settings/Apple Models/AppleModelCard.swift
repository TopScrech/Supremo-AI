import ScrechKit

struct AppleModelCard: View {
    @Environment(ChatAppModel.self) private var appModel
    @Environment(\.dismiss) private var dismiss
    
    private let model: AppleModel
    
    init(_ model: AppleModel) {
        self.model = model
    }
    
    var body: some View {
        let unavailabilityReason = model.unavailabilityReason
        
        HStack {
            VStack(alignment: .leading, spacing: 5) {
                Label(model.name, systemImage: model.systemImage)
                    .headline()
                
                Text(unavailabilityReason ?? model.summary)
                    .caption()
                    .secondary()
                
                ModelCapabilitiesView(isReasoning: model.supportsReasoning, supportsTools: true, supportsImages: model.supportsImages)
                
                if model == .privateCloudCompute, unavailabilityReason == nil {
                    CloudQuotaView()
                }
            }
            
            Spacer()
            
            if unavailabilityReason == nil, let chat = appModel.selectedChat {
                AsyncButton("Select") {
                    await appModel.assignModel(ModelFile(model), to: chat)
                    dismiss()
                }
#if !os(visionOS)
                .buttonStyle(.glass)
#endif
                .foregroundStyle(.foreground)
            }
        }
    }
}
