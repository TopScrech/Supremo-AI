import ScrechKit

/// What a model can do besides writing text
struct ModelCapabilitiesView: View {
    let isReasoning: Bool
    let supportsTools: Bool
    let supportsImages: Bool
    
    var body: some View {
        if isReasoning || supportsTools || supportsImages {
            HStack {
                if isReasoning {
                    Label("Reasoning", systemImage: "brain")
                }
                
                if supportsTools {
                    Label("Tools", systemImage: "wrench.and.screwdriver")
                }
                
                if supportsImages {
                    Label("Images", systemImage: "photo")
                }
            }
            .labelIconToTitleSpacing(2)
            .caption()
            .foregroundStyle(.tertiary)
        }
    }
}
