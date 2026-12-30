import SwiftUI

struct ScrollToBottomButton: View {
    let action: () -> Void
    
    var body: some View {
        Button("Scroll to bottom", systemImage: "arrow.down", action: action)
            .labelStyle(.iconOnly)
            .buttonBorderShape(.circle)
#if os(visionOS)
            .buttonStyle(.bordered)
#else
            .buttonStyle(.glass)
#endif
    }
}
