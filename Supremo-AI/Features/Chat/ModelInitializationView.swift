import SwiftUI

struct ModelInitializationView: View {
    let chat: ChatConfiguration
    let state: ModelInitializationState
    let message: String?
    let progress: Double?
    let initializeAction: () -> Void
    let ejectAction: () -> Void
    let editAction: () -> Void
    
    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: state.systemImage)
        } description: {
            Text(description)
        } actions: {
            if state == .initializing {
                ModelInitializationProgressView(progress)
            } else {
                HStack {
                    Button("Chat Settings", systemImage: "slider.horizontal.3", action: editAction)
#if !os(visionOS)
                        .buttonStyle(.glass)
#endif
                    Button(buttonTitle, systemImage: buttonImage, action: initializeAction)
#if !os(visionOS)
                        .buttonStyle(.glassProminent)
#endif
                }
            }
        }
    }
    
    private var title: String {
        state == .idle ? chat.modelName : state.title
    }
    
    private var description: String {
        switch state {
        case .initializing: "Loading \(chat.modelName) before the first message"
        case .failed: message ?? "The selected model could not be loaded"
        case .ready: "\(chat.modelName) is ready for chat"
        case .idle: "Using the \(chat.settings.modelSettingsTemplate) template"
        }
    }
    
    private var buttonTitle: String {
        state == .failed ? "Try Again" : "Initialize Model"
    }
    
    private var buttonImage: String {
        state == .failed ? "arrow.clockwise" : "power"
    }
}
