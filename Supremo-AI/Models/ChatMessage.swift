import Foundation

struct ChatMessage: Identifiable, Codable, Equatable {
    var id = UUID()
    var role: ChatRole
    var text: String
    var targetText: String?
    var createdAt = Date()
    var attachmentName: String?
    /// Files in `ChatImageStore`
    var imageNames: [String]?
    /// Files attached to this message, unlike the chat's documents they are always included
    var documents: [RAGDocument]?
    /// Maps shown before the text of a reply
    var mapSearches: [MapSearch]?
    var generationStartedAt: Date?
    var firstTokenAt: Date?
    var reasoningCompletedAt: Date?
    var generationCompletedAt: Date?
    
    init(role: ChatRole, text: String, targetText: String? = nil, createdAt: Date = Date(), attachmentName: String? = nil, generationStartedAt: Date? = nil, firstTokenAt: Date? = nil, generationCompletedAt: Date? = nil) {
        self.role = role
        self.text = text
        self.targetText = targetText
        self.createdAt = createdAt
        self.attachmentName = attachmentName
        self.generationStartedAt = generationStartedAt
        self.firstTokenAt = firstTokenAt
        self.generationCompletedAt = generationCompletedAt
    }
    
    var timeToFirstToken: TimeInterval? {
        guard let generationStartedAt, let firstTokenAt else { return nil }
        return firstTokenAt.timeIntervalSince(generationStartedAt)
    }
    
    var reasoningSummary: String {
        guard let firstTokenAt, let endDate = reasoningCompletedAt ?? generationCompletedAt else { return "Thoughts" }
        
        let seconds = endDate.timeIntervalSince(firstTokenAt).rounded()
        guard seconds >= 2 else { return "Thought briefly" }
        
        let duration = Duration.seconds(seconds).formatted(.units(allowed: [.minutes, .seconds], width: .wide))
        return "Thought for \(duration)"
    }
    
    var tokensPerSecond: Double? {
        guard let firstTokenAt else { return nil }
        let output = targetText ?? text
        let tokenCount = ChatMessageTokenCounter.count(in: output)
        guard tokenCount > 0 else { return nil }
        
        let endDate = generationCompletedAt ?? Date()
        let generationDuration = endDate.timeIntervalSince(firstTokenAt)
        guard generationDuration > 0 else { return nil }
        
        return Double(tokenCount) / generationDuration
    }
}
