import Foundation

/// A place found with Apple Maps
nonisolated struct MapPlace: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var address: String?
    /// The city with its state or country
    var city: String?
    var latitude: Double
    var longitude: Double
    /// Meters from the user, only for searches near them
    var distance: Double?
    
    var distanceText: String? {
        distance.map {
            Measurement(value: $0, unit: UnitLength.meters).formatted(.measurement(width: .abbreviated, usage: .road))
        }
    }
    
    var mapsURL: URL? {
        URL(string: "https://maps.apple.com/")?.appending(queryItems: [
            URLQueryItem(name: "ll", value: "\(latitude),\(longitude)"),
            URLQueryItem(name: "q", value: name)
        ])
    }
}
