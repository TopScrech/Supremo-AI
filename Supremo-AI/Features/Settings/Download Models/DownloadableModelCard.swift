import ScrechKit

struct DownloadableModelCard: View {
    @Environment(ChatAppModel.self) private var appModel
    @State private var isNotForAllAudiencesAlertPresented = false
    @State private var isCheckingNotForAllAudiences = false
    @State private var versionSelectionModel: DownloadableModel?
    
    private let model: DownloadableModel
    
    init(_ model: DownloadableModel) {
        self.model = model
    }
    
    var body: some View {
        let downloadState = appModel.latestDownloadState(for: model)
        
        let isDownloaded = appModel.isDownloaded(model)
        let capacityErrorMessage = appModel.downloadCapacityErrorMessage(for: model)
        
        HStack {
            VStack(alignment: .leading, spacing: 5) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(model.family)
                        .headline()
                    
                    if !model.supportsVersionSelection || model.isReasoning || model.supportsTools {
                        HStack {
                            if !model.supportsVersionSelection {
                                Label(model.quantization, systemImage: "tag")
                                Label(model.displaySize, systemImage: "externaldrive")
                            }
                            
                            if model.isReasoning {
                                Label("Reasoning", systemImage: "brain")
                            }
                            
                            if model.supportsTools {
                                Label("Tools", systemImage: "wrench.and.screwdriver")
                            }
                        }
                        .labelIconToTitleSpacing(2)
                        .caption()
                        .foregroundStyle(.tertiary)
                    }
                }
                
                if let downloadState, downloadState.isDownloading {
                    ProgressView(value: downloadState.progress)
                    
                    Text(downloadState.statusText)
                        .caption()
                        .secondary()
                        .monospacedDigit()
                    
                } else if let downloadState, let errorMessage = downloadState.errorMessage {
                    Text(errorMessage)
                        .caption()
                        .foregroundStyle(.red)
                    
                } else if let capacityErrorMessage, !model.supportsVersionSelection {
                    Text(capacityErrorMessage)
                        .caption()
                        .foregroundStyle(.red)
                }
            }
            
            Spacer()
            
            if isDownloaded && !model.supportsVersionSelection && downloadState?.isDownloading != true {
                SFButton("checkmark") {}
                    .foregroundStyle(.green)
                    .headline()
                    .disabled(true)
#if !os(visionOS)
                    .buttonStyle(.glassProminent)
#endif
                    .buttonBorderShape(.circle)
                
            } else if downloadState?.isDownloading != true {
                AsyncButton {
                    if model.supportsVersionSelection {
                        versionSelectionModel = model
                    } else {
                        await prepareDownload()
                    }
                } label: {
                    // Stays tappable so other versions can still be downloaded
                    Label(isDownloaded ? "Versions" : "Download", systemImage: isDownloaded ? "checkmark" : "arrow.down")
                        .labelStyle(.iconOnly)
                }
                .disabled((capacityErrorMessage != nil && !model.supportsVersionSelection) || isCheckingNotForAllAudiences)
#if !os(visionOS)
                .buttonStyle(.glassProminent)
#endif
                .buttonBorderShape(.circle)
            }
        }
        .contentShape(.rect)
        .contextMenu {
            Button("Copy download link", systemImage: "link") {
                copy(model.url.absoluteString)
            }
            
            if model.huggingFaceModelCardURL != nil {
                Button("Copy model card link", systemImage: "link", action: copyHuggingFaceModelCardLink)
            }
        }
        .alert("Not for all audiences", isPresented: $isNotForAllAudiencesAlertPresented) {
            Button("Cancel", role: .cancel) {}
            AsyncButton("Download", action: startDownload)
        } message: {
            Text("This repository has been marked as containing sensitive content and may contain potentially harmful and sensitive information")
        }
        .sheet(item: $versionSelectionModel) { model in
            NavigationStack {
                DownloadableModelVersionsSheet(model)
            }
        }
    }
    
    private func prepareDownload() async {
        guard !isCheckingNotForAllAudiences else { return }
        
        isCheckingNotForAllAudiences = true
        
        if await appModel.isMarkedNotForAllAudiences(model) {
            isNotForAllAudiencesAlertPresented = true
        } else {
            await startDownload()
        }
        
        isCheckingNotForAllAudiences = false
    }
    
    private func startDownload() async {
        await appModel.download(model)
    }
    
    private func copyHuggingFaceModelCardLink() {
        guard let url = model.huggingFaceModelCardURL else { return }
        
        copy(url.absoluteString)
    }
    
    private func copy(_ text: String) {
#if os(iOS) || os(visionOS)
        UIPasteboard.general.string = text
#elseif os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
#endif
    }
}
