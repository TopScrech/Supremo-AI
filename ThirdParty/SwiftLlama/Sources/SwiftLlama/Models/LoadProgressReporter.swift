/// Passed through llama.cpp as the progress callback's user data
final class LoadProgressReporter {
    private let handler: @Sendable (Double) -> Void
    private var lastPercent = -1

    init(_ handler: @escaping @Sendable (Double) -> Void) {
        self.handler = handler
    }

    /// llama.cpp reports after every tensor, so only whole percent changes are forwarded
    func report(_ progress: Float) {
        let percent = Int(progress * 100)
        guard percent != lastPercent else { return }

        lastPercent = percent
        handler(Double(progress))
    }
}
