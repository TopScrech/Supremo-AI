import ScrechKit
import UniformTypeIdentifiers

struct DocumentsView: View {
    @Binding private var chat: ChatConfiguration
    
    init(_ chat: Binding<ChatConfiguration>) {
        _chat = chat
    }
    
    @State private var showNewDocument = false
    @State private var showImporter = false
    
    var body: some View {
        Section {
            if !chat.documents.isEmpty {
                Toggle("Use documents in replies", isOn: $chat.settings.rag.isEnabled)
                
                if chat.settings.rag.isEnabled {
                    Stepper("Documents per reply \(chat.settings.rag.maxAnswerCount)", value: $chat.settings.rag.maxAnswerCount, in: 1...12)
                }
                
                ForEach(chat.documents) { document in
                    RAGDocumentCard(document)
                        .swipeActions {
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                chat.documents.removeAll { $0.id == document.id }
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
        } header: {
            Text("Documents")
        } footer: {
            Text("The model can use matching documents to answer")
        }
        .onChange(of: chat.documents.count) { oldValue, newValue in
            if newValue > oldValue {
                chat.settings.rag.isEnabled = true
            }
        }
        .sheet($showNewDocument) {
            NavigationStack {
                NewDocumentView($chat.documents)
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
        chat.documents.append(RAGDocument(title: url.deletingPathExtension().lastPathComponent, text: text))
    }
}
