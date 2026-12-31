/// Why a search near the user has no places yet
nonisolated enum MapLocationState: String, Codable {
    case requested, denied, unavailable
}
