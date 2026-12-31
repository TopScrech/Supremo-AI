import Foundation

nonisolated struct MapSearchRequest: Codable, Equatable {
    var query: String
    /// A city or area, or `userLocation`
    var near: String?
    
    /// What models write to search around the user
    static let userLocation = "me"
    
    var isNearUser: Bool {
        near == Self.userLocation
    }
    
    var title: String {
        if isNearUser {
            return "\(query) closest to you"
        }
        
        return near.map { "\(query), \($0)" } ?? query
    }
}

nonisolated extension MapSearchRequest {
    /// Reads what a model wrote, returns nil without a query
    init?(cleaning query: String, near: String?) {
        guard var query = Self.cleaned(query) else { return nil }
        var near = near.flatMap(Self.cleaned)
        
        // Models often leave "near me" in the query, which Maps doesn't understand
        if let match = query.firstMatch(of: #/^(.+?)[\s,]+(?:(?:near(?:est)?|clos(?:e|est)|next)(?:\s+to)?\s+(?:me|my\s+location)|around\s+(?:me|here)|near\s?by|near\s+here)$/#.ignoresCase()),
           let subject = Self.cleaned(String(match.output.1)) {
            query = subject
            near = near ?? Self.userLocation
        }
        
        if let area = near, Self.isUserLocation(area) {
            near = Self.userLocation
        }
        
        // Maps finds "ramen in Tokyo" elsewhere, but searches well inside an area
        if let range = query.range(of: " in ", options: [.caseInsensitive, .backwards]),
           let subject = Self.cleaned(String(query[..<range.lowerBound])),
           let area = Self.cleaned(String(query[range.upperBound...])) {
            query = subject
            near = near ?? area
        }
        
        // Models tend to fill in every argument, even when the place itself is the query
        self.init(query: query, near: near == query ? nil : near)
    }
    
    private static func isUserLocation(_ area: String) -> Bool {
        let area = area.lowercased().replacing("’", with: "'")
        let pattern = #/(?:(?:near|around|close\s+to|closest\s+to)\s+)?(?:me|here|(?:the\s+)?user(?:'s)?(?:\s+(?:current\s+)?location)?|(?:(?:my|your)\s+)?(?:current\s+)?location)|near\s?by/#
        return area.wholeMatch(of: pattern) != nil
    }
    
    private static func cleaned(_ value: String) -> String? {
        let value = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let isMissing = value.isEmpty || ["null", "none"].contains(value.lowercased())
        return isMissing ? nil : value
    }
}
