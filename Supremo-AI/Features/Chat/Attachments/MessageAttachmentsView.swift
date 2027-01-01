import ScrechKit

struct MessageAttachmentsView: View {
    private let attachments: MessageAttachments
    
    init(_ attachments: MessageAttachments) {
        self.attachments = attachments
    }
    
    private var imageSize: CGFloat {
        attachments.imageNames.count == 1 ? 200 : 120
    }
    
    var body: some View {
        VStack(alignment: .trailing) {
            if !attachments.imageNames.isEmpty {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(imageSize)), count: min(attachments.imageNames.count, 2)), alignment: .trailing) {
                    ForEach(attachments.imageNames, id: \.self) {
                        ChatImageView($0, size: imageSize)
                    }
                }
                .fixedSize()
            }
            
            ForEach(attachments.documents) {
                AttachedDocumentView($0)
            }
        }
    }
}
