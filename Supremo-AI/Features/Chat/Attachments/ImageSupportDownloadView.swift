import ScrechKit

/// The download that lets a model see images
struct ImageSupportDownloadView: View {
    @Environment(ChatAppModel.self) private var appModel
    
    private let model: DownloadableModel
    
    init(_ model: DownloadableModel) {
        self.model = model
    }
    
    var body: some View {
        if let state = appModel.downloadStateEntry(for: model.fileName).state {
            VStack(alignment: .leading) {
                if state.isDownloading {
                    Text("Downloading image support")
                    
                    ProgressView(value: state.progress)
                    
                    Text(state.statusText)
                        .monospacedDigit()
                } else if let errorMessage = state.errorMessage {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }
            }
            .caption()
            .secondary()
            .padding(.horizontal)
        }
    }
}
