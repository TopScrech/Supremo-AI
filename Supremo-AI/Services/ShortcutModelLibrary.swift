import Foundation

struct ShortcutModelLibrary {
    private let store = JSONFileStore()

    func localModels() throws -> [ModelFile] {
        try store.ensureDirectories()
        var modelFiles = ((try? store.load([ModelFile].self, from: "models.json")) ?? []).map(normalizedModel)
        refreshModelFilesFromDisk(&modelFiles)
        return (modelFiles + AppleModel.allCases.map { ModelFile($0) }).filter(\.isRunnableChatModel)
    }

    func selectedModel(for chat: ChatConfiguration, preferredModelID: UUID?, in modelFiles: [ModelFile]) -> ModelFile? {
        if let preferredModelID,
           let preferredModel = modelFiles.first(where: { $0.id == preferredModelID && $0.isRunnableChatModel }) {
            return preferredModel
        }

        // Text is only sent to a server when that model was picked, never in place of a missing one
        let localModels = modelFiles.filter { $0.appleModel != .privateCloudCompute }

        if let modelFileID = chat.modelFileID,
           let selectedModel = (preferredModelID == nil ? modelFiles : localModels).first(where: { $0.id == modelFileID && $0.isRunnableChatModel }) {
            return selectedModel
        }

        return localModels.first { $0.isRunnableChatModel }
    }

    private func refreshModelFilesFromDisk(_ modelFiles: inout [ModelFile]) {
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: store.modelsURL,
            includingPropertiesForKeys: [.fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else { return }

        let discoveredModels = urls
            .filter { $0.pathExtension == "gguf" || $0.lastPathComponent.hasSuffix(".gguf.download") }
            .map(discoveredModel)

        modelFiles.removeAll { model in
            guard let localURL = model.localURL else { return false }
            return !FileManager.default.fileExists(atPath: localURL.path())
        }

        modelFiles.removeAll { $0.isPartialDownload == true }

        for model in discoveredModels where !modelFiles.contains(where: { $0.localURL?.path() == model.localURL?.path() || $0.fileName == model.fileName }) {
            modelFiles.append(model)
        }
    }

    private func discoveredModel(from url: URL) -> ModelFile {
        let isPartialDownload = url.lastPathComponent.hasSuffix(".download")
        let completeFileName = isPartialDownload ? String(url.lastPathComponent.dropLast(".download".count)) : url.lastPathComponent
        let displayName = URL(filePath: completeFileName).deletingPathExtension().lastPathComponent
        let catalogModel = catalogModel(for: completeFileName)

        return ModelFile(
            displayName: catalogModel?.family ?? displayName,
            fileName: url.lastPathComponent,
            localURL: url,
            remoteURL: catalogModel?.downloadURL(for: completeFileName),
            quantization: isPartialDownload ? "Partial" : ModelQuantization.value(from: completeFileName, fallback: "Local"),
            family: catalogModel?.inference ?? inferredInferenceKind(from: completeFileName),
            isMultimodalProjector: ModelFile.isMultimodalProjectorFileName(completeFileName),
            isPartialDownload: isPartialDownload
        )
    }
    
    private func normalizedModel(_ model: ModelFile) -> ModelFile {
        guard ModelFile.isMultimodalProjectorFileName(model.fileName), !model.isMultimodalProjector else {
            return model
        }
        
        var normalizedModel = model
        normalizedModel.isMultimodalProjector = true
        return normalizedModel
    }
    
    private func catalogModel(for fileName: String) -> DownloadableModel? {
        ModelCatalog.featured.first {
            $0.fileName == fileName || $0.matchesVersionFileName(fileName)
        } ?? ModelCatalog.legacyModel(for: fileName)
    }

    private func inferredInferenceKind(from fileName: String) -> InferenceKind {
        let lowercasedFileName = fileName.lowercased()
        if lowercasedFileName.localizedStandardContains("gemma") { return .gemma }
        if lowercasedFileName.localizedStandardContains("deepseek") { return .deepseek }
        if lowercasedFileName.localizedStandardContains("qwen") { return .qwen }
        if lowercasedFileName.localizedStandardContains("gpt-oss") || lowercasedFileName.localizedStandardContains("gptoss") { return .gptOSS }
        if lowercasedFileName.localizedStandardContains("baichuan") { return .baichuan }
        if lowercasedFileName.localizedStandardContains("phi") { return .phi }
        if lowercasedFileName.localizedStandardContains("mistral") || lowercasedFileName.localizedStandardContains("ministral") { return .mistral }
        if lowercasedFileName.localizedStandardContains("nemotron") { return .nemotron }
        if lowercasedFileName.localizedStandardContains("lfm2") { return .lfm2 }
        return .llama
    }
}
