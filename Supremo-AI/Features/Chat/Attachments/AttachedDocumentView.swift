import ScrechKit

struct AttachedDocumentView: View {
    private let document: RAGDocument
    
    init(_ document: RAGDocument) {
        self.document = document
    }
    
    var body: some View {
        Label(document.title, systemImage: "doc.text")
            .subheadline()
            .lineLimit(1)
            .truncationMode(.middle)
            .padding(.horizontal)
            .padding(.vertical, 10)
            .background(.fill.tertiary, in: .rect(cornerRadius: 16))
    }
}
