import Foundation

/// A map search a model asked for while writing a reply
nonisolated struct MapSearch: Identifiable, Codable, Equatable {
    var id = UUID()
    var request: MapSearchRequest
    /// Nil until the search finishes, and when it was stopped or failed
    var places: [MapPlace]?
    var region: MapRegion?
    /// Only set while a search near the user waits for their location or couldn't get it
    var locationState: MapLocationState?
    
    var isPending: Bool {
        places == nil && (locationState == nil || locationState == .requested)
    }
}
