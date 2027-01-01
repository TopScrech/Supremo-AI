import ScrechKit

struct DocumentsView: View {
    @Binding private var chat: ChatConfiguration
    
    init(_ chat: Binding<ChatConfiguration>) {
        _chat = chat
    }
    
    @State private var showNewDocument = false
    @State private var showImporter = false
    @State private var errorMessage: String?
    @State private var showError = false
    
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
        .fileImporter(isPresented: $showImporter, allowedContentTypes: AttachmentReader.documentTypes) { result in
            if let url = try? result.get() {
                Task {
                    await importDocument(from: url)
                }
            }
        }
        .alert("Couldn't import", isPresented: $showError) {
            
        } message: {
            Text(errorMessage ?? "")
        }
    }
    
    private func importDocument(from url: URL) async {
        do {
            chat.documents.append(try await AttachmentReader.document(from: url))
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
    }
}
