import PDFKit
import UniformTypeIdentifiers

/// Reads files picked outside the app
nonisolated enum AttachmentReader {
    static let documentTypes: [UTType] = [.pdf, .plainText, .text, .json]
    
    static func isImage(_ url: URL) -> Bool {
        UTType(filenameExtension: url.pathExtension)?.conforms(to: .image) == true
    }
    
    @concurrent
    static func data(from url: URL) async throws -> Data {
        try accessing(url) {
            try Data(contentsOf: url)
        }
    }
    
    @concurrent
    static func document(from url: URL) async throws -> RAGDocument {
        let text = try accessing(url) {
            try text(from: url)
        }
        .trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard !text.isEmpty else { throw AttachmentError.emptyDocument }
        return RAGDocument(title: url.deletingPathExtension().lastPathComponent, text: text)
    }
    
    private static func text(from url: URL) throws -> String {
        if UTType(filenameExtension: url.pathExtension)?.conforms(to: .pdf) == true {
            guard let document = PDFDocument(url: url) else { throw AttachmentError.unreadableDocument }
            return document.string ?? ""
        }
        
        var encoding = String.Encoding.utf8
        
        guard let text = try? String(contentsOf: url, usedEncoding: &encoding) else {
            throw AttachmentError.unreadableDocument
        }
        
        return text
    }
    
    private static func accessing<Value>(_ url: URL, _ read: () throws -> Value) throws -> Value {
        let didAccess = url.startAccessingSecurityScopedResource()
        defer {
            if didAccess {
                url.stopAccessingSecurityScopedResource()
            }
        }
        
        return try read()
    }
}
