import MapKit

struct MapSearchService {
    /// Enough to choose from without filling a small model's context
    private static let maximumPlaceCount = 8
    /// About 2 km in degrees
    private static let minimumAreaSpan = 0.02
    
    /// Fills in the places and the region of a search
    func results(for search: MapSearch) async throws -> MapSearch {
        let request = search.request
        var response: MKLocalSearch.Response?
        
        if let near = request.near {
            // Without the area, Maps would return places around the user instead
            if let area = try await area(named: near) {
                response = try await landmark(named: request.query, in: area)
                
                if response == nil {
                    response = try await self.response(to: request.query, in: area)
                }
            }
        } else {
            response = try await self.response(to: request.query)
        }
        
        var search = search
        search.places = response?.mapItems.prefix(Self.maximumPlaceCount).map(place) ?? []
        search.region = response.map { region($0.boundingRegion) }
        return search
    }
    
    private func area(named name: String) async throws -> MKCoordinateRegion? {
        guard let response = try await response(to: name), let coordinate = response.mapItems.first?.location.coordinate else { return nil }
        
        let region = region(response.boundingRegion).framing(latitude: coordinate.latitude, longitude: coordinate.longitude)
        var area = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: region.latitude, longitude: region.longitude),
            span: MKCoordinateSpan(latitudeDelta: region.latitudeDelta, longitudeDelta: region.longitudeDelta)
        )
        
        // A landmark only covers itself, so its surroundings are added
        area.span.latitudeDelta = max(area.span.latitudeDelta, Self.minimumAreaSpan)
        area.span.longitudeDelta = max(area.span.longitudeDelta, Self.minimumAreaSpan)
        return area
    }
    
    /// A search limited to an area prefers businesses named after a landmark, while one without it finds only the landmark
    private func landmark(named name: String, in area: MKCoordinateRegion) async throws -> MKLocalSearch.Response? {
        guard let response = try await response(to: name),
              response.mapItems.count == 1, let coordinate = response.mapItems.first?.location.coordinate,
              abs(coordinate.latitude - area.center.latitude) <= area.span.latitudeDelta / 2,
              abs(coordinate.longitude - area.center.longitude) <= area.span.longitudeDelta / 2 else { return nil }
        
        return response
    }
    
    /// Returns nil when nothing was found
    private func response(to query: String, in region: MKCoordinateRegion? = nil) async throws -> MKLocalSearch.Response? {
        try Task.checkCancellation()
        
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        
        if let region {
            request.region = region
            request.regionPriority = .required
        } else {
            // Maps otherwise prefers similar names around the user to a famous place far away
            request.region = MKCoordinateRegion(.world)
        }
        
        do {
            let response = try await MKLocalSearch(request: request).start()
            return response.mapItems.isEmpty ? nil : response
        } catch let error as MKError where error.code == .placemarkNotFound {
            return nil
        }
    }
    
    private func place(for item: MKMapItem) -> MapPlace {
        MapPlace(
            name: item.name ?? item.address?.shortAddress ?? "Unnamed place",
            address: item.address?.fullAddress.split(whereSeparator: \.isNewline).joined(separator: ", "),
            latitude: item.location.coordinate.latitude,
            longitude: item.location.coordinate.longitude
        )
    }
    
    private func region(_ region: MKCoordinateRegion) -> MapRegion {
        MapRegion(
            latitude: region.center.latitude,
            longitude: region.center.longitude,
            latitudeDelta: region.span.latitudeDelta,
            longitudeDelta: region.span.longitudeDelta
        )
    }
}
