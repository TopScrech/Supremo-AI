import Foundation

nonisolated struct MapSearchRequest: Codable, Equatable {
    var query: String
    var near: String?
    
    var title: String {
        near.map { "\(query), \($0)" } ?? query
    }
}

nonisolated extension MapSearchRequest {
    /// Reads what a model wrote, returns nil without a query
    init?(cleaning query: String, near: String?) {
        guard var query = Self.cleaned(query) else { return nil }
        var near = near.flatMap(Self.cleaned)
        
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
    
    private static func cleaned(_ value: String) -> String? {
        let value = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let isMissing = value.isEmpty || ["null", "none"].contains(value.lowercased())
        return isMissing ? nil : value
    }
}
