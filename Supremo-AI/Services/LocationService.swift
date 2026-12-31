import CoreLocation

/// Finds the user once, only for searches near them
struct LocationService {
    private static let timeout = Duration.seconds(15)
    
    /// The system hasn't asked the user yet, or they allowed it only once before
    var needsPermission: Bool {
        CLLocationManager().authorizationStatus == .notDetermined
    }
    
    /// Shows the system's permission alert and returns once the user has allowed access
    func requestPermission() async throws {
#if os(macOS)
        let manager = CLLocationManager()
        manager.requestWhenInUseAuthorization()
        defer { withExtendedLifetime(manager) {} }
#else
        let session = CLServiceSession(authorization: .whenInUse)
        defer { session.invalidate() }
#endif
        
        try await waitForPermission()
    }
    
    /// Answering the alert can take a while, so only what follows it has a time limit
    func currentLocation() async throws -> CLLocation {
        try await requestPermission()
        
        return try await withThrowingTaskGroup(of: CLLocation.self) { group in
            group.addTask {
                try await Self.firstLocation()
            }
            
            group.addTask {
                try await Task.sleep(for: Self.timeout)
                throw LocationError.unavailable
            }
            
            defer { group.cancelAll() }
            guard let location = try await group.next() else { throw LocationError.unavailable }
            return location
        }
    }
    
    private func waitForPermission() async throws {
        for try await update in CLLocationUpdate.liveUpdates() {
            if update.authorizationDenied || update.authorizationDeniedGlobally || update.authorizationRestricted {
                throw LocationError.denied
            }
            
            if update.location != nil || !needsPermission { return }
        }
        
        try Task.checkCancellation()
        throw LocationError.unavailable
    }
    
    private static func firstLocation() async throws -> CLLocation {
        for try await update in CLLocationUpdate.liveUpdates() {
            if update.authorizationDenied || update.authorizationDeniedGlobally || update.authorizationRestricted {
                throw LocationError.denied
            }
            
            if let location = update.location { return location }
        }
        
        try Task.checkCancellation()
        throw LocationError.unavailable
    }
}
