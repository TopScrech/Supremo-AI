import Foundation

/// A place found with Apple Maps
nonisolated struct MapPlace: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var address: String?
    var latitude: Double
    var longitude: Double
    
    var mapsURL: URL? {
        URL(string: "https://maps.apple.com/")?.appending(queryItems: [
            URLQueryItem(name: "ll", value: "\(latitude),\(longitude)"),
            URLQueryItem(name: "q", value: name)
        ])
    }
}
