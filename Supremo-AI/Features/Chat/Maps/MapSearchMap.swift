import MapKit
import ScrechKit

/// A map with a marker for every place of a search
struct MapSearchMap: View {
    private let places: [MapPlace]
    private let interactionModes: MapInteractionModes
    
    @Binding private var selection: UUID?
    @State private var position: MapCameraPosition
    
    init(_ search: MapSearch, selection: Binding<UUID?>, interactionModes: MapInteractionModes = .all) {
        places = search.places ?? []
        self.interactionModes = interactionModes
        _selection = selection
        _position = State(initialValue: Self.position(for: search))
    }
    
    var body: some View {
        Map(position: $position, interactionModes: interactionModes, selection: $selection) {
            ForEach(places) { place in
                Marker(place.name, coordinate: CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude))
                    .tag(place.id)
            }
        }
    }
    
    /// A single place keeps the region of its result, so a city isn't shown as a street
    private static func position(for search: MapSearch) -> MapCameraPosition {
        guard let places = search.places, places.count == 1, let place = places.first,
              let region = search.region?.framing(latitude: place.latitude, longitude: place.longitude) else { return .automatic }
        
        return .region(MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: region.latitude, longitude: region.longitude),
            span: MKCoordinateSpan(latitudeDelta: region.latitudeDelta, longitudeDelta: region.longitudeDelta)
        ))
    }
}
