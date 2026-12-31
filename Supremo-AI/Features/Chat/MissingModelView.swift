import SwiftUI

struct MissingModelView: View {
    let chat: ChatConfiguration
    let installAction: () -> Void
    let editAction: () -> Void
    
    var body: some View {
        ContentUnavailableView {
            if let appleModel = chat.appleModel {
                Label("\(appleModel.name) Unavailable", systemImage: appleModel.systemImage)
            } else {
                Label("No Model Selected", systemImage: "shippingbox")
            }
        } description: {
            Text(chat.appleModel?.unavailabilityReason ?? "Install a GGUF model or select another model before chatting")
        } actions: {
            HStack {
                Button("Select Model", systemImage: "slider.horizontal.3", action: editAction)
                    .foregroundStyle(.foreground)
#if !os(visionOS)
                    .buttonStyle(.glass)
#endif
                Button("Install Model", systemImage: "arrow.down.circle", action: installAction)
#if !os(visionOS)
                    .buttonStyle(.glassProminent)
#endif
            }
        }
    }
}
