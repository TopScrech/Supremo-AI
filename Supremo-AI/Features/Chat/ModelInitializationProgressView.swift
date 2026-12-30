import ScrechKit

struct ModelInitializationProgressView: View {
    private let progress: Double?
    
    init(_ progress: Double?) {
        self.progress = progress
    }
    
    var body: some View {
        // Only reading the model file reports progress, creating the context after it does not
        if let progress, progress < 1 {
            ProgressView(value: progress) {
                Text("Loading Model")
            } currentValueLabel: {
                Text(progress, format: .percent.precision(.fractionLength(0)))
                    .monospacedDigit()
            }
            .animation(.default, value: progress)
            .frame(maxWidth: 300)
        } else {
            ProgressView("Preparing")
        }
    }
}

#Preview {
    VStack {
        ModelInitializationProgressView(0.4)
        
        ModelInitializationProgressView(nil)
    }
    .scenePadding()
}
