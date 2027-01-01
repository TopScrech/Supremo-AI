import PhotosUI
import ScrechKit
import UniformTypeIdentifiers

struct AttachmentButton: View {
    @Environment(ChatAppModel.self) private var appModel
    
    @Binding var attachments: DraftAttachments
    let imageSupport: ImageSupport
    let isDisabled: Bool
    
    @State private var showPhotos = false
    @State private var showFiles = false
    @State private var pickedPhotos: [PhotosPickerItem] = []
    @State private var errorMessage: String?
    @State private var showError = false
    @State private var imageSupportSize: Int?
    
    private var canAddImages: Bool {
        imageSupport == .ready && attachments.remainingImageCount > 0
    }
    
    private var fileTypes: [UTType] {
        AttachmentReader.documentTypes + (canAddImages ? [.image] : [])
    }
    
    var body: some View {
        Menu("Attach", systemImage: "plus") {
            switch imageSupport {
            case .ready:
                Button("Photos", systemImage: "photo") {
                    showPhotos = true
                }
                .disabled(!canAddImages)
                
            case .needsDownload(let model):
                Button {
                    download(model)
                } label: {
                    Label("Download Image Support", systemImage: "arrow.down.circle")
                    
                    Text(imageSupportSize.map { "Lets this model see images, \($0.formatted(.byteCount(style: .file)))" } ?? "Lets this model see images")
                }
                .disabled(appModel.downloadStateEntry(for: model.fileName).state?.isDownloading == true)
                
            case .unsupported:
                Button {} label: {
                    Label("Photos", systemImage: "photo")
                    
                    Text("This model doesn't support images")
                }
                .disabled(true)
            }
            
            Button("Files", systemImage: "folder") {
                showFiles = true
            }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.plain)
        .subheadline()
        .secondary()
        .padding(6)
        .contentShape(.circle)
        .disabled(isDisabled)
        .task(id: imageSupport) {
            guard case .needsDownload(let model) = imageSupport else { return }
            imageSupportSize = await appModel.downloadSize(of: model)
        }
        .photosPicker(isPresented: $showPhotos, selection: $pickedPhotos, maxSelectionCount: max(1, attachments.remainingImageCount), matching: .images)
        .onChange(of: pickedPhotos) { _, items in
            guard !items.isEmpty else { return }
            pickedPhotos = []
            
            Task {
                await addPhotos(items)
            }
        }
        .fileImporter(isPresented: $showFiles, allowedContentTypes: fileTypes, allowsMultipleSelection: true) { result in
            Task {
                await addFiles(result)
            }
        }
        .alert("Couldn't attach", isPresented: $showError) {
            
        } message: {
            Text(errorMessage ?? "")
        }
    }
    
    private func download(_ model: DownloadableModel) {
        var model = model
        // Lets the free space be checked first
        model.sizeBytes = imageSupportSize
        
        Task {
            await appModel.download(model)
        }
    }
    
    private func addPhotos(_ items: [PhotosPickerItem]) async {
        for item in items {
            do {
                guard let data = try await item.loadTransferable(type: Data.self) else {
                    throw AttachmentError.unreadableImage
                }
                
                try await addImage(data)
            } catch {
                show(error)
            }
        }
    }
    
    private func addFiles(_ result: Result<[URL], Error>) async {
        do {
            for url in try result.get() {
                if AttachmentReader.isImage(url) {
                    try await addImage(AttachmentReader.data(from: url))
                } else {
                    attachments.documents.append(try await AttachmentReader.document(from: url))
                }
            }
        } catch {
            show(error)
        }
    }
    
    private func addImage(_ data: Data) async throws {
        guard attachments.remainingImageCount > 0 else { return }
        attachments.images.append(try await ChatImageStore.draft(from: data))
    }
    
    private func show(_ error: Error) {
        errorMessage = error.localizedDescription
        showError = true
    }
}
