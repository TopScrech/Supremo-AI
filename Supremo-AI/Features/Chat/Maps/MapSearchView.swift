import ScrechKit

/// The map a model showed in its reply
struct MapSearchView: View {
    private let search: MapSearch
    private let isSearching: Bool
    
    @State private var selection: UUID?
    @State private var isExpanded = false
    
    init(_ search: MapSearch, isSearching: Bool) {
        self.search = search
        self.isSearching = isSearching
    }
    
    var body: some View {
        VStack(alignment: .leading) {
            // A map with places speaks for itself
            if search.places?.isEmpty != false {
                Label(title, systemImage: search.locationState == nil ? "map" : "location.slash")
                    .subheadline()
                    .secondary()
                    .symbolEffect(.pulse, isActive: isSearching)
            }
            
            if search.locationState == .denied {
                LocationSettingsLink()
                    .subheadline()
            }
            
            if let places = search.places, !places.isEmpty {
                // Fixed in place, a movable map would catch the scrolling of the transcript
                MapSearchMap(search, selection: $selection, interactionModes: [])
                    .aspectRatio(1.6, contentMode: .fit)
                    .clipShape(.rect(cornerRadius: 20))
                    .overlay(alignment: .topTrailing) {
                        Button("Expand Map", systemImage: "arrow.up.left.and.arrow.down.right", action: expand)
                            .labelStyle(.iconOnly)
                            .buttonStyle(.bordered)
                            .buttonBorderShape(.circle)
                            .background(.regularMaterial, in: .circle)
                            .padding(8)
                    }
                
                if let place = places.first(where: { $0.id == selection }) ?? (places.count == 1 ? places.first : nil) {
                    MapPlaceRow(place)
                }
            }
        }
        .sheet(isPresented: $isExpanded) {
            MapSearchSheet(search, selection: selection)
        }
    }
    
    private var title: String {
        if isSearching {
            return "Searching Maps for \(search.request.title)"
        }
        
        switch search.locationState {
        case .denied: return "Location access is turned off"
        case .unavailable: return "Couldn't find your location"
        case .requested: return "Location wasn't shared"
        case nil: break
        }
        
        return search.places == nil ? "Couldn't search Maps" : "Nothing found for \(search.request.title)"
    }
    
    private func expand() {
        isExpanded = true
    }
}

#Preview {
    MapSearchView(
        MapSearch(
            request: MapSearchRequest(query: "Museums", near: "Vienna"),
            places: [
                MapPlace(name: "Albertina", address: "Albertinaplatz 1, 1010 Vienna", latitude: 48.2046, longitude: 16.3679),
                MapPlace(name: "Belvedere", address: "Prinz Eugen-Straße 27, 1030 Vienna", latitude: 48.1915, longitude: 16.3809)
            ]
        ),
        isSearching: false
    )
    .scenePadding()
}
