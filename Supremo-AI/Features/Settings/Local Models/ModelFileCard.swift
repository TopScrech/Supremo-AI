import ScrechKit

struct ModelFileCard: View {
    @Environment(ChatAppModel.self) private var appModel
    @Environment(\.dismiss) private var dismiss
    
    private let model: ModelFile
    
    private var displaySize: String {
        if model.isPartialDownload == true, let statusText = downloadState?.statusText {
            return statusText
        }
        
        guard
            let localURL = model.localURL,
            let fileSize = try? localURL.resourceValues(forKeys: [.fileSizeKey]).fileSize
        else {
            return "Unknown size"
        }
        
        return fileSize.formatted(.byteCount(style: .file))
    }
    
    private var completeFileName: String {
        let downloadFileSuffix = ".download"
        return model.fileName.hasSuffix(downloadFileSuffix) ? String(model.fileName.dropLast(downloadFileSuffix.count)) : model.fileName
    }
    
    private var downloadState: DownloadState? {
        appModel.downloadStateEntry(for: completeFileName).state
    }
    
    init(_ model: ModelFile) {
        self.model = model
    }
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 5) {
                Text(model.displayName)
                    .headline()
                
                HStack {
                    if model.isPartialDownload != true {
                        Label(model.quantization, systemImage: "tag")
                    }
                    
                    Label(displaySize, systemImage: "internaldrive")
                        .monospacedDigit()
                    
                    if model.isMultimodalProjector {
                        Label("Projector", systemImage: "photo")
                    }
                    
                    if ModelCatalog.legacyModel(for: completeFileName) != nil {
                        Label("Legacy", systemImage: "clock.arrow.circlepath")
                    }
                }
                .labelIconToTitleSpacing(2)
                .caption()
                .foregroundStyle(.tertiary)
                
                if !model.isMultimodalProjector {
                    ModelCapabilitiesView(
                        isReasoning: model.isReasoning,
                        supportsTools: model.supportsTools,
                        supportsImages: model.supportsImages || appModel.projector(for: model) != nil
                    )
                }
                
                if model.isPartialDownload == true, downloadState?.isDownloading == true {
                    ProgressView(value: downloadState?.progress)
                }
            }
            
            Spacer()
            
            if model.isRunnableChatModel {
                if let chat = appModel.selectedChat {
                    AsyncButton("Select") {
                        await appModel.assignModel(model, to: chat)
                        dismiss()
                    }
#if !os(visionOS)
                    .buttonStyle(.glass)
#endif
                    .foregroundStyle(.foreground)
                }
            } else if model.isPartialDownload == true, downloadState?.isDownloading != true {
                AsyncButton("Continue Download") {
                    await appModel.continueDownload(model)
                }
#if !os(visionOS)
                .buttonStyle(.glassProminent)
#endif
                .padding(.top, 5)
            }
        }
        .swipeActions {
            Button("Delete", systemImage: "trash", role: .destructive) {
                appModel.deleteModel(model)
            }
            .labelStyle(.iconOnly)
        }
        .contextMenu {
            Button("Delete", systemImage: "trash", role: .destructive) {
                appModel.deleteModel(model)
            }
        }
    }
}
