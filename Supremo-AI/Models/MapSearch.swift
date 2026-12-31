import Foundation

/// A map search a model asked for while writing a reply
nonisolated struct MapSearch: Identifiable, Codable, Equatable {
    var id = UUID()
    var request: MapSearchRequest
    /// Nil until the search finishes, and when it was stopped or failed
    var places: [MapPlace]?
    var region: MapRegion?
}
