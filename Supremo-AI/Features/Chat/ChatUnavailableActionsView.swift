import ScrechKit

struct ChatUnavailableActionsView: View {
    let isModelReady: Bool
    let isInferenceBackendAvailable: Bool
    let initializationState: ModelInitializationState
    let initializationMessage: String?
    let selectModelAction: () -> Void
    let installModelAction: () -> Void
    let initializeAction: () -> Void
    
    var body: some View {
        HStack {
            if !isModelReady {
                Button("Select Model", systemImage: "shippingbox", action: selectModelAction)
#if !os(visionOS)
                    .buttonStyle(.glass)
#endif
                
                Button("Install Model", systemImage: "arrow.down.circle", action: installModelAction)
#if !os(visionOS)
                    .buttonStyle(.glassProminent)
#endif
            } else if !isInferenceBackendAvailable {
                Button("Install Model", systemImage: "arrow.down.circle", action: installModelAction)
#if !os(visionOS)
                    .buttonStyle(.glassProminent)
#endif
            } else {
                VStack {
                    if initializationState == .failed, let initializationMessage {
                        Text(initializationMessage)
                            .footnote()
                            .secondary()
                            .multilineTextAlignment(.center)
                    }
                    
                    Button(initializationButtonTitle, systemImage: initializationButtonImage, action: initializeAction)
#if !os(visionOS)
                        .buttonStyle(.glassProminent)
#endif
                }
                .padding(.horizontal)
            }
        }
    }
    
    private var initializationButtonTitle: String {
        initializationState == .failed ? "Try Again" : "Initialize Model"
    }
    
    private var initializationButtonImage: String {
        initializationState == .failed ? "arrow.clockwise" : "power"
    }
}
