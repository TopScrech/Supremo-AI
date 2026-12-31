import ScrechKit

/// Explains why the location is needed before the system asks for it
struct MapLocationRequestView: View {
    @Environment(ChatAppModel.self) private var appModel
    
    private let request: MapSearchRequest
    
    init(_ request: MapSearchRequest) {
        self.request = request
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Your location is needed", systemImage: "location")
                .headline()
            
            // There is no way to decline here, App Review expects such a message to always lead to the system's alert
            Text("It's used to search Apple Maps for \(request.title)")
                .subheadline()
                .secondary()
            
            Button("Continue", systemImage: "location.fill", action: appModel.continueWithLocation)
                .buttonStyle(.borderedProminent)
                .disabled(appModel.isAskingForLocation)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.quaternary, in: .rect(cornerRadius: 20))
    }
}

#Preview {
    MapLocationRequestView(MapSearchRequest(query: "Grocery stores", near: MapSearchRequest.userLocation))
        .scenePadding()
        .environment(ChatAppModel())
}
