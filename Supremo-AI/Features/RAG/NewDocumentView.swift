import SwiftUI

struct NewDocumentView: View {
    @Environment(\.dismiss) private var dismiss
    
    @Binding private var documents: [RAGDocument]
    
    @State private var title = ""
    @State private var text = ""
    
    init(_ documents: Binding<[RAGDocument]>) {
        _documents = documents
    }
    
    var body: some View {
        Form {
            Section("Document") {
                TextField("Title", text: $title)
                TextField("Text", text: $text, axis: .vertical)
                    .lineLimit(6...16)
            }
        }
        .navigationTitle("Add Document")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel", systemImage: "xmark") {
                    dismiss()
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Add", systemImage: "checkmark") {
                    documents.append(RAGDocument(title: title, text: text))
                    dismiss()
                }
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }
}
