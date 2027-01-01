import Foundation

/// A picked image that isn't part of a message yet
nonisolated struct DraftImage: Identifiable, Equatable {
    /// Also its file name once the message is sent
    let id: String
    let data: Data
    
    init(id: String = "\(UUID().uuidString).jpg", data: Data) {
        self.id = id
        self.data = data
    }
}
