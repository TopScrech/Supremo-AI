import ScrechKit

/// A square preview of an attached image
struct ChatImageView: View {
    @Environment(\.displayScale) private var displayScale
    
    private let name: String
    private let data: Data?
    private let size: CGFloat
    
    @State private var image: CGImage?
    
    init(_ name: String, data: Data? = nil, size: CGFloat) {
        self.name = name
        self.data = data
        self.size = size
    }
    
    var body: some View {
        // The size is known before the image loads, so nothing moves
        Rectangle()
            .fill(.fill.tertiary)
            .frame(width: size, height: size)
            .overlay {
                if let image {
                    Image(decorative: image, scale: displayScale)
                        .resizable()
                        .scaledToFill()
                }
            }
            .clipShape(.rect(cornerRadius: 16))
            .accessibilityElement()
            .accessibilityLabel("Attached image")
            .accessibilityAddTraits(.isImage)
            .task(id: name) {
                // Large enough to fill the square with wide images too
                image = await ChatImageStore.thumbnail(of: name, data: data, maximumPixelSize: Int(size * displayScale * 2))
            }
    }
}
