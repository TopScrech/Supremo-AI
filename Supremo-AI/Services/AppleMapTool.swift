import FoundationModels

/// Gives Apple's models the map search as a native tool, which they call while writing a reply
nonisolated struct AppleMapTool: Tool {
    static let instructions = """
    You can help with any topic. Answer questions, write and chat as usual, the tool is only an addition for places.
    
    Use the \(MapTool.name) tool for every question about where something is, places to visit, eat, shop or stay at, and maps. \
    Call it right away without asking first, and never make up places. \
    The app finds the user's location itself, so never ask where they are before searching
    """
    
    @Generable
    struct Arguments {
        @Guide(description: "What to look for, such as coffee, ramen, Eiffel Tower, an address or a city")
        var query: String
        
        // Required, as the on-device model tends to forget the city when it can be left out
        @Guide(description: "The city or area to search in, such as Berlin or Tokyo. For a landmark, the city you know it is in. Empty when unknown")
        var near: String
        
        // Apart from the city, as the on-device model otherwise searches near the user for everything
        @Guide(description: "True only if the user wrote near me, closest to me or nearby. False for landmarks and when a city is named")
        var isNearUser: Bool
        
        init(_ request: MapSearchRequest) {
            query = request.query
            near = request.isNearUser ? "" : request.near ?? ""
            isNearUser = request.isNearUser
        }
        
        /// The on-device model often says a search is near the user when it also names a city, so the city is what counts
        var request: MapSearchRequest? {
            var request = MapSearchRequest(cleaning: query, near: near)
            
            if isNearUser, request?.near == nil, near.allSatisfy(\.isWhitespace) {
                request?.near = MapSearchRequest.userLocation
            }
            
            return request
        }
    }
    
    let name = MapTool.name
    let description = "Searches Apple Maps and shows the user a map with the places it finds"
    let search: MapSearchHandler
    
    func call(arguments: Arguments) async throws -> String {
        guard let request = arguments.request else { return "The query is empty" }
        
        guard let result = try await search(request) else {
            return "No more searches are possible, answer with the places you already have"
        }
        
        return MapTool.resultText(for: result, isNew: true)
    }
}
