import SwiftUI

/// Opens the settings where location access can be turned back on
struct LocationSettingsLink: View {
#if os(macOS)
    private let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices")
#else
    private let url = URL(string: "app-settings:")
#endif
    
    var body: some View {
        if let url {
            Link("Open Settings", destination: url)
        }
    }
}

#Preview {
    LocationSettingsLink()
}
