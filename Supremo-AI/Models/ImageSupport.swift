/// Whether images can be attached in a chat
enum ImageSupport: Equatable {
    case unsupported, ready
    /// The model needs another file to see images
    case needsDownload(DownloadableModel)
}
