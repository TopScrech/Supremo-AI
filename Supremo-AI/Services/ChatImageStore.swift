import ImageIO
import UniformTypeIdentifiers

/// Keeps the images of messages next to the chats, which only store their names
nonisolated enum ChatImageStore {
    /// More detail than models use
    private static let maximumPixelSize = 1536
    
    private static var directoryURL: URL {
        URL.documentsDirectory.appending(path: "LLMChat/Images")
    }
    
    static func url(for name: String) -> URL {
        directoryURL.appending(path: name)
    }
    
    /// Converts any image to a smaller JPEG without its metadata, such as where it was taken
    @concurrent
    static func draft(from data: Data) async throws -> DraftImage {
        guard let image = thumbnail(of: data, maximumPixelSize: maximumPixelSize) else {
            throw AttachmentError.unreadableImage
        }
        
        let result = NSMutableData()
        
        guard let destination = CGImageDestinationCreateWithData(result, UTType.jpeg.identifier as CFString, 1, nil) else {
            throw AttachmentError.unreadableImage
        }
        
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw AttachmentError.unreadableImage }
        return DraftImage(data: result as Data)
    }
    
    @concurrent
    static func thumbnail(of name: String, data: Data?, maximumPixelSize: Int) async -> CGImage? {
        guard let data = data ?? (try? Data(contentsOf: url(for: name))) else { return nil }
        return thumbnail(of: data, maximumPixelSize: maximumPixelSize)
    }
    
    static func save(_ data: Data, as name: String) throws {
        let url = url(for: name)
        guard !FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) else { return }
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }
    
    static func deleteAll(except names: Set<String>) {
        let urls = (try? FileManager.default.contentsOfDirectory(at: directoryURL, includingPropertiesForKeys: nil)) ?? []
        
        for url in urls where !names.contains(url.lastPathComponent) {
            try? FileManager.default.removeItem(at: url)
        }
    }
    
    private static func thumbnail(of data: Data, maximumPixelSize: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maximumPixelSize
        ] as CFDictionary)
    }
}
