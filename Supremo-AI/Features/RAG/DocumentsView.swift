import ScrechKit
import UniformTypeIdentifiers

struct DocumentsView: View {
    @Binding private var documents: [RAGDocument]
    
    init(_ documents: Binding<[RAGDocument]>) {
        _documents = documents
    }
    
    @State private var showNewDocument = false
    @State private var showImporter = false
    
    var body: some View {
        Section("Documents for RAG") {
            if documents.isEmpty {
                ContentUnavailableView("No Documents", systemImage: "doc.text.magnifyingglass", description: Text("Add text documents to make RAG answers available"))
            } else {
                ForEach(documents) { document in
                    RAGDocumentCard(document)
                        .swipeActions {
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                documents.removeAll { $0.id == document.id }
                            }
                        }
                }
            }
            
            Button("Add Text", systemImage: "plus") {
                showNewDocument = true
            }
            
            Button("Import File", systemImage: "doc.badge.plus") {
                showImporter = true
            }
        }
        .sheet($showNewDocument) {
            NavigationStack {
                NewDocumentView($documents)
            }
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.plainText, .text, .json]) { result in
            if let url = try? result.get() {
                importDocument(from: url)
            }
        }
    }
    
    private func importDocument(from url: URL) {
        let didAccess = url.startAccessingSecurityScopedResource()
        defer {
            if didAccess {
                url.stopAccessingSecurityScopedResource()
            }
        }
        
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return }
        documents.append(RAGDocument(title: url.deletingPathExtension().lastPathComponent, text: text))
    }
}
