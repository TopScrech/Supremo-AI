import ScrechKit

/// The attachments of the message being written
struct DraftAttachmentsView: View {
    @Binding private var attachments: DraftAttachments
    
    init(_ attachments: Binding<DraftAttachments>) {
        _attachments = attachments
    }
    
    var body: some View {
        ScrollView(.horizontal) {
            HStack {
                ForEach(attachments.images) { image in
                    ChatImageView(image.id, data: image.data, size: 64)
                        .overlay(alignment: .topTrailing) {
                            RemoveAttachmentButton {
                                attachments.images.removeAll { $0.id == image.id }
                            }
                        }
                }
                
                ForEach(attachments.documents) { document in
                    HStack(spacing: 0) {
                        AttachedDocumentView(document)
                            .frame(maxWidth: 220)
                        
                        RemoveAttachmentButton {
                            attachments.documents.removeAll { $0.id == document.id }
                        }
                    }
                }
            }
        }
        .scrollIndicators(.hidden)
    }
}
