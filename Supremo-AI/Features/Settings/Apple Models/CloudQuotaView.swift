import ScrechKit
import FoundationModels

/// Shows nothing until the daily limit of Private Cloud Compute is close
struct CloudQuotaView: View {
    private var quota: PrivateCloudComputeLanguageModel.QuotaUsage {
        AppleModel.cloudModel.quotaUsage
    }
    
    private var message: String? {
        if quota.isLimitReached {
            guard let resetDate = quota.resetDate else { return "Daily limit reached" }
            return "Daily limit reached, resets \(resetDate.formatted(.relative(presentation: .named)))"
        }
        
        if case .belowLimit(let usage) = quota.status, usage.isApproachingLimit {
            return "Close to the daily limit"
        }
        
        return nil
    }
    
    var body: some View {
        if let message {
            HStack {
                Label(message, systemImage: "gauge.with.dots.needle.67percent")
                    .secondary()
                
                if let suggestion = quota.limitIncreaseSuggestion {
                    Button("Show Options", action: suggestion.show)
                }
            }
            .caption()
        }
    }
}
