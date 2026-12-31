import SwiftUI

struct ComposerModelMenuSection: View {
    let models: [ModelFile]
    let selectedID: UUID?
    let selectAction: (ModelFile) -> Void
    
    var body: some View {
        Section {
            ForEach(models) { model in
                Button {
                    selectAction(model)
                } label: {
                    if model.id == selectedID {
                        Label(model.displayName, systemImage: "checkmark")
                    } else {
                        Text(model.displayName)
                    }
                    
                    Text(model.quantization)
                }
            }
        }
    }
}
