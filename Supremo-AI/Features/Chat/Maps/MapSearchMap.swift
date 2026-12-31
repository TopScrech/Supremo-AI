import MapKit
import ScrechKit

/// A map with a marker for every place of a search
struct MapSearchMap: View {
    private let places: [MapPlace]
    private let interactionModes: MapInteractionModes
    private let showsUser: Bool
    
    @Binding private var selection: UUID?
    @State private var position: MapCameraPosition
    
    init(_ search: MapSearch, selection: Binding<UUID?>, interactionModes: MapInteractionModes = .all) {
        places = search.places ?? []
        self.interactionModes = interactionModes
        showsUser = search.request.isNearUser
        _selection = selection
        _position = State(initialValue: Self.position(for: search))
    }
    
    var body: some View {
        Map(position: $position, interactionModes: interactionModes, selection: $selection) {
            ForEach(places) { place in
                Marker(place.name, coordinate: CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude))
                    .tag(place.id)
            }
            
            if showsUser {
                UserAnnotation()
            }
        }
    }
    
    /// A single place keeps the region of its result, so a city isn't shown as a street. Searches near the user keep the area they were made in
    private static func position(for search: MapSearch) -> MapCameraPosition {
        if search.request.isNearUser, let region = search.region {
            return position(for: region)
        }
        
        guard let places = search.places, places.count == 1, let place = places.first,
              let region = search.region?.framing(latitude: place.latitude, longitude: place.longitude) else { return .automatic }
        
        return position(for: region)
    }
    
    private static func position(for region: MapRegion) -> MapCameraPosition {
        .region(MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: region.latitude, longitude: region.longitude),
            span: MKCoordinateSpan(latitudeDelta: region.latitudeDelta, longitudeDelta: region.longitudeDelta)
        ))
    }
}
