import SwiftUI

/// Makes the small icons under a message easy to tap, about 44 points in size, without making their row taller
struct MessageActionButtonStyle: ButtonStyle {
    /// Added on every side of the icon, rows use it to line the icons up with their edges
    static let tapPadding = 15.0
    
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(Self.tapPadding)
            .contentShape(.rect)
#if os(visionOS)
            .hoverEffect()
#endif
            .opacity(configuration.isPressed ? 0.5 : 1)
            .padding(.vertical, -Self.tapPadding)
    }
}
