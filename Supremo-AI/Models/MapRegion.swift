/// The part of the map that search results cover
nonisolated struct MapRegion: Codable, Equatable {
    var latitude: Double
    var longitude: Double
    var latitudeDelta: Double
    var longitudeDelta: Double
    
    /// Maps sometimes stretches the region of a faraway place to the user, which leaves the place at its edge
    func framing(latitude placeLatitude: Double, longitude placeLongitude: Double) -> MapRegion {
        let isCentered = abs(placeLatitude - latitude) <= latitudeDelta * 0.4 &&
        abs(placeLongitude - longitude) <= longitudeDelta * 0.4
        
        // About 1 km around the place
        return isCentered ? self : MapRegion(latitude: placeLatitude, longitude: placeLongitude, latitudeDelta: 0.01, longitudeDelta: 0.01)
    }
}
