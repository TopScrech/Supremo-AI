import Foundation

nonisolated extension [MapSearch] {
    /// Puts in the result of a search and removes earlier ones that it corrects
    func finishing(with result: MapSearch) -> [MapSearch] {
        let searches = map { $0.id == result.id ? result : $0 }
        guard result.places?.isEmpty == false else { return searches }
        return searches.filter { !result.corrects($0) }
    }
}

nonisolated private extension MapSearch {
    /// Models add the city when a search without one found the wrong place
    func corrects(_ search: MapSearch) -> Bool {
        guard search.id != id, search.request.near == nil, request.near != nil else { return false }
        
        return request.query.localizedCaseInsensitiveContains(search.request.query) ||
        search.request.query.localizedCaseInsensitiveContains(request.query)
    }
}
