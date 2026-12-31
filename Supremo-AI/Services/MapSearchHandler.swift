/// Searches the map and shows the result in the chat, returns nil once a reply has used all of its searches
typealias MapSearchHandler = @MainActor @Sendable (MapSearchRequest) async throws -> MapSearch?
