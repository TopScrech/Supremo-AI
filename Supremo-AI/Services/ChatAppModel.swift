import CoreLocation
import OSLog

@Observable
final class ChatAppModel {
    var chats: [ChatConfiguration] = []
    var selectedChatID: UUID?
    var modelFiles: [ModelFile] = []
    var downloadableModels = ModelCatalog.featured
    var downloadStates: [String: DownloadState] = [:]
    var downloadCapacityErrorMessages: [String: String] = [:]
    private var latestDownloadFileNames: [String: String] = [:]
    var modelInitializationStates: [UUID: ModelInitializationState] = [:]
    var modelInitializationMessages: [UUID: String] = [:]
    var modelLoadProgress: [UUID: Double] = [:]
    var isGenerating = false
    /// The system's location alert is open
    private(set) var isAskingForLocation = false
    var isTestingAllModels = false
    var testAllModelsStatus: String?
    var searchText = ""
    var typingAnimationEnabled = UserDefaults.standard.object(forKey: AppStorageKey.typingAnimationEnabled) as? Bool ?? true
    
    private let store = JSONFileStore()
    private let ragIndexer = RAGIndexer()
    private let remoteFileSizeResolver = RemoteFileSizeResolver()
    private let mapSearchService = MapSearchService()
    private let locationService = LocationService()
    private static let maximumMapSearchCount = 3
    private let inferenceEngine: LocalInferenceEngine = AppInferenceEngine()
    private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "AI-Chats", category: "ChatAppModel")
    private var refreshingDownloadSizes = Set<String>()
    private var huggingFaceMetadataCache: [String: HuggingFaceModelMetadata] = [:]
    private var generationTask: Task<Void, Never>?
    private var typingTask: Task<Void, Never>?
    /// Searches waiting for the user to continue with their location
    @ObservationIgnored private var locationRequests: [AsyncStream<Void>.Continuation] = []
    @ObservationIgnored private var titleTask: Task<Void, Never>?
    @ObservationIgnored private var testAllModelsTask: Task<Void, Never>?
    @ObservationIgnored private var downloadStateEntries: [String: DownloadStateEntry] = [:]
    
    var isInferenceBackendAvailable: Bool {
        inferenceEngine.isAvailable
    }
    
    var selectedChat: ChatConfiguration? {
        guard let selectedChatID else { return nil }
        return chats.first { $0.id == selectedChatID }
    }
    
    var filteredChats: [ChatConfiguration] {
        guard !searchText.isEmpty else { return chats }
        return chats.filter {
            $0.title.localizedStandardContains(searchText) ||
            $0.modelName.localizedStandardContains(searchText)
        }
    }
    
    /// Apple's models that work on this device
    var appleModels: [ModelFile] {
        AppleModel.allCases.map { ModelFile($0) }.filter(\.isRunnableChatModel)
    }
    
    var localChatModels: [ModelFile] {
        modelFiles
            .filter(\.isRunnableChatModel)
            .sorted {
                $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending
            }
    }
    
    /// Used when nothing was picked, so it never sends messages to a server
    private var defaultChatModel: ModelFile? {
        modelFiles.first(where: \.isRunnableChatModel) ?? (AppleModel.onDevice.isAvailable ? ModelFile(.onDevice) : nil)
    }
    
    var localModelsSizeDescription: String {
        let totalBytes = modelFiles.reduce(0) { total, model in
            guard let localURL = model.localURL else { return total }
            return total + fileSize(for: localURL)
        }
        
        return totalBytes.formatted(.byteCount(style: .file))
    }
    
    var downloadableModelFamilies: [DownloadableModelFamily] {
        var families: [DownloadableModelFamily] = []
        var versionSelectionIDs = Set<String>()
        
        for model in downloadableModels {
            if model.supportsVersionSelection {
                guard versionSelectionIDs.insert(model.versionSelectionID).inserted else { continue }
            }
            
            if let index = families.firstIndex(where: { $0.name == model.familyDisplayName }) {
                families[index].models.append(model)
            } else {
                families.append(DownloadableModelFamily(name: model.familyDisplayName, models: [model]))
            }
        }
        
        return families
    }
    
    func downloadCapacityErrorMessage(for model: DownloadableModel) -> String? {
        downloadCapacityErrorMessages[model.fileName] ?? resolvedDownloadCapacityErrorMessage(for: model)
    }
    
    func downloadStateEntry(for fileName: String) -> DownloadStateEntry {
        if let entry = downloadStateEntries[fileName] {
            return entry
        }
        
        let entry = DownloadStateEntry(state: downloadStates[fileName])
        downloadStateEntries[fileName] = entry
        return entry
    }
    
    /// The latest download started from a catalog model, which has the file name of the picked version
    func latestDownloadState(for model: DownloadableModel) -> DownloadState? {
        downloadStateEntry(for: latestDownloadFileNames[model.fileName] ?? model.fileName).state
    }
    
    func isDownloaded(_ model: DownloadableModel) -> Bool {
        modelFiles.contains {
            $0.isAvailableLocally && ($0.fileName == model.fileName || catalogModel(for: $0.fileName)?.fileName == model.fileName)
        }
    }
    
    private func resolvedDownloadCapacityErrorMessage(for model: DownloadableModel) -> String? {
        guard
            let remainingBytes = remainingDownloadBytes(for: model),
            let availableStorageBytes = StorageCapacity.availableForImportantUsage
        else {
            return nil
        }
        
        if remainingBytes > availableStorageBytes {
            return "Too large for the available storage"
        }
        
        guard let modelSizeBytes = model.sizeBytes else { return nil }
        let availableMemoryBytes = StorageCapacity.availableMemory
        
        if modelSizeBytes > availableMemoryBytes {
            return "Too large for the available VRAM"
        }
        
        return nil
    }
    
    func isMarkedNotForAllAudiences(_ model: DownloadableModel) async -> Bool {
        do {
            let metadata = try await huggingFaceModelMetadata(for: model)
            let tags = metadata.tags + (metadata.cardData?.tags ?? [])
            return tags.contains("not-for-all-audiences")
        } catch {
            logger.error("Unable to fetch metadata for \(model.fileName): \(error.localizedDescription)")
            return false
        }
    }
    
    func downloadableVersions(for model: DownloadableModel) async throws -> [DownloadableModel] {
        let metadata = try await huggingFaceModelMetadata(for: model)
        guard let modelID = huggingFaceModelID(from: model.sourceURL ?? model.url) else {
            throw URLError(.unsupportedURL)
        }
        
        return metadata.siblings
            .filter { model.matchesVersionFileName($0.rfilename) }
            .compactMap {
                downloadableModelVersion(from: $0, model: model, modelID: modelID)
            }
            .sorted {
                switch ($0.sizeBytes, $1.sizeBytes) {
                case let (lhs?, rhs?) where lhs != rhs:
                    return lhs < rhs
                    
                case (nil, _?):
                    return false
                    
                case (_?, nil):
                    return true
                    
                default:
                    return $0.fileName.localizedStandardCompare($1.fileName) == .orderedAscending
                }
            }
    }
    
    func load() {
        do {
            typingAnimationEnabled = UserDefaults.standard.object(forKey: AppStorageKey.typingAnimationEnabled) as? Bool ?? true
            try store.ensureDirectories()
            let savedChats = try? store.load([ChatConfiguration].self, from: "chats.json")
            chats = savedChats ?? [ChatConfiguration.sample]
            for index in chats.indices {
                chats[index].resolveTitleSource()
            }
            finishPersistedTypingAnimations()
            modelFiles = ((try? store.load([ModelFile].self, from: "models.json")) ?? []).map(normalizedModelFile)
            refreshModelFilesFromDisk()
            if savedChats == nil {
                assignDefaultModel(toChatAt: 0)
            } else {
                deleteUnusedImages()
            }
            selectedChatID = chats.first?.id
            try save()
        } catch {
            logger.error("\(error.localizedDescription)")
            chats = [ChatConfiguration.sample]
            selectedChatID = chats.first?.id
        }
    }
    
    func save() throws {
        try store.save(chats, to: "chats.json")
        try store.save(modelFiles.filter { $0.isPartialDownload != true }, to: "models.json")
    }
    
    func createChat() {
        let chat = ChatConfiguration(title: ChatConfiguration.placeholderTitle, titleSource: .placeholder, modelName: "No model selected")
        chats.insert(chat, at: 0)
        assignDefaultModel(toChatAt: 0)
        selectedChatID = chat.id
        persistStatus()
    }
    
    /// Starts a chat with the model of another one, which is ready right away when it is already loaded
    func createChat(withModelOf chat: ChatConfiguration) {
        let model = chat.appleModel.map { ModelFile($0) } ?? modelFiles.first { $0.id == chat.modelFileID }
        let isLoaded = isModelInitialized(for: chat)
        createChat()
        
        guard let model, model.isRunnableChatModel else { return }
        assign(model, toChatAt: 0)
        persistStatus()
        
        if isLoaded, !isGenerating {
            let newChat = chats[0]
            
            Task {
                await initializeModel(for: newChat)
            }
        }
    }
    
    private func assignDefaultModel(toChatAt index: Int) {
        assign(defaultChatModel, toChatAt: index)
    }
    
    private func assign(_ model: ModelFile?, toChatAt index: Int) {
        chats[index].modelFileID = model?.id
        chats[index].modelName = model?.displayName ?? "No model selected"
        // A local model's format is applied when it loads
        chats[index].settings.prompt.promptFormat = PromptSettings().promptFormat
        
        if let model, model.appleModel != nil {
            chats[index].applyAutomaticTemplate(for: model)
        }
    }
    
    func duplicateChat(_ chat: ChatConfiguration) {
        var copy = chat
        copy.id = UUID()
        copy.title = "\(chat.title) Copy"
        copy.createdAt = Date()
        copy.updatedAt = Date()
        chats.insert(copy, at: 0)
        selectedChatID = copy.id
        persistStatus()
    }
    
    func renameChat(_ chat: ChatConfiguration, title: String) {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty, let index = chats.firstIndex(where: { $0.id == chat.id }) else { return }
        
        chats[index].title = trimmedTitle
        chats[index].titleSource = .custom
        chats[index].updatedAt = Date()
        persistStatus()
    }
    
    func deleteChat(_ chat: ChatConfiguration) {
        let wasSelected = selectedChatID == chat.id
        chats.removeAll { $0.id == chat.id }
        if wasSelected {
            selectedChatID = nil
        }
        deleteUnusedImages()
        persistStatus()
    }
    
    private func deleteUnusedImages() {
        ChatImageStore.deleteAll(except: Set(chats.flatMap(\.messages).flatMap { $0.imageNames ?? [] }))
    }
    
    func deleteChats(at offsets: IndexSet) {
        let chatsToDelete = offsets.compactMap { filteredChats.indices.contains($0) ? filteredChats[$0] : nil }
        chatsToDelete.forEach(deleteChat)
    }
    
    func updateChat(_ chat: ChatConfiguration) {
        guard let index = chats.firstIndex(where: { $0.id == chat.id }) else { return }
        let existingChat = chats[index]
        var updated = chat
        // The passed copy can be older than messages and names that arrived while it was being edited
        updated.messages = existingChat.messages
        updated.title = existingChat.title
        updated.titleSource = existingChat.titleSource
        updated.updatedAt = Date()
        chats[index] = updated
        selectedChatID = updated.id
        persistStatus()
        
        let didChangeModel = existingChat.modelFileID != updated.modelFileID
        let didChangeSettings = existingChat.settings != updated.settings
        
        if didChangeModel, updated.appleModel != nil, existingChat.appleModel == nil, !isGenerating {
            // Apple's models don't replace the loaded one, which would stay in memory
            Task {
                await unloadModel(for: existingChat)
            }
        }
        
        if didChangeModel || (didChangeSettings && !isModelInitialized(for: updated)) {
            modelInitializationStates[updated.id] = .idle
            modelInitializationMessages[updated.id] = nil
        } else if existingChat.settings.prediction.requiresReload(for: updated.settings.prediction), !isGenerating {
            // Everything else is applied to the loaded model with the next message
            Task {
                await initializeModel(for: updated)
            }
        }
    }
    
    func isModelReady(for chat: ChatConfiguration) -> Bool {
        guard let modelFileID = chat.modelFileID else { return false }
        if let appleModel = chat.appleModel { return appleModel.isAvailable }
        return modelFiles.contains { $0.id == modelFileID && $0.isRunnableChatModel }
    }
    
    func canRunChat(_ chat: ChatConfiguration) -> Bool {
        isModelReady(for: chat) && isInferenceBackendAvailable && isModelInitialized(for: chat)
    }
    
    func isModelInitialized(for chat: ChatConfiguration) -> Bool {
        modelInitializationState(for: chat) == .ready
    }
    
    func modelInitializationState(for chat: ChatConfiguration) -> ModelInitializationState {
        // The system loads Apple's models itself
        chat.appleModel == nil ? modelInitializationStates[chat.id] ?? .idle : .ready
    }
    
    func initializeModel(for chat: ChatConfiguration) async {
        guard let chatIndex = chats.firstIndex(where: { $0.id == chat.id }) else { return }
        guard chats[chatIndex].appleModel == nil, isModelReady(for: chats[chatIndex]), isInferenceBackendAvailable else { return }
        
        modelInitializationStates[chat.id] = .initializing
        modelInitializationMessages[chat.id] = nil
        
        if chats[chatIndex].settings.prompt.isUnconfigured,
           let model = modelFiles.first(where: { $0.id == chats[chatIndex].modelFileID }) {
            chats[chatIndex].applyAutomaticTemplate(for: ggufTemplateEnrichedModel(model))
            persistStatus()
        }
        
        var initializationChat = chats[chatIndex]
        initializationChat.modelFileURL = modelFiles.first { $0.id == initializationChat.modelFileID }?.localURL
        
        do {
            try await loadModel(for: initializationChat)
            modelInitializationStates[chat.id] = .ready
            modelInitializationMessages[chat.id] = nil
            logger.info("Initialized model \(initializationChat.modelName)")
        } catch {
            modelInitializationStates[chat.id] = .failed
            modelInitializationMessages[chat.id] = error.localizedDescription
            logger.error("\(error.localizedDescription)")
        }
    }
    
    private func loadModel(for chat: ChatConfiguration) async throws {
        await cancelTitle()
        
        let (progressUpdates, continuation) = AsyncStream.makeStream(of: Double.self, bufferingPolicy: .bufferingNewest(1))
        
        let progressTask = Task {
            for await progress in progressUpdates {
                modelLoadProgress[chat.id] = progress
            }
        }
        
        var loadError: Error?
        
        do {
            try await inferenceEngine.prepare(chat: chat) {
                continuation.yield($0)
            }
        } catch {
            loadError = error
        }
        
        // Waits for the last update so it can't arrive after the progress is cleared
        continuation.finish()
        await progressTask.value
        modelLoadProgress[chat.id] = nil
        
        if let loadError {
            throw loadError
        }
    }
    
    private func unloadModel(for chat: ChatConfiguration) async {
        var ejectionChat = chat
        ejectionChat.modelFileURL = modelFiles.first { $0.id == chat.modelFileID }?.localURL
        await cancelTitle()
        await inferenceEngine.eject(chat: ejectionChat)
    }
    
    func ejectModel(for chat: ChatConfiguration) async {
        await unloadModel(for: chat)
        modelInitializationStates[chat.id] = .idle
        modelInitializationMessages[chat.id] = nil
        logger.info("Ejected model \(chat.modelName)")
    }
    
    func testAllModels() {
        guard testAllModelsTask == nil else { return }
        
        testAllModelsTask = Task { [weak self] in
            await self?.runTestAllModels()
        }
    }
    
    func stopTestingAllModels() {
        guard isTestingAllModels else { return }
        
        testAllModelsStatus = "Stopping"
        testAllModelsTask?.cancel()
        stopGenerating()
    }
    
    private func runTestAllModels() async {
        guard !isTestingAllModels else { return }
        
        let models = modelFiles.filter(\.isRunnableChatModel)
        guard let firstModel = models.first else {
            testAllModelsStatus = "No local models available"
            testAllModelsTask = nil
            return
        }
        
        isTestingAllModels = true
        testAllModelsStatus = "Preparing \(firstModel.displayName)"
        
        let chat = ChatConfiguration(title: "All Model Test", titleSource: .custom, modelName: firstModel.displayName, modelFileID: firstModel.id)
        chats.insert(chat, at: 0)
        selectedChatID = chat.id
        persistStatus()
        
        defer {
            isTestingAllModels = false
            testAllModelsStatus = nil
            testAllModelsTask = nil
            persistStatus()
        }
        
        for model in models {
            guard !Task.isCancelled else { return }
            guard let currentChat = chats.first(where: { $0.id == chat.id }) else { return }
            
            testAllModelsStatus = "Testing \(model.displayName)"
            await assignModel(model, to: currentChat)
            
            guard let assignedChat = chats.first(where: { $0.id == chat.id }) else { return }
            await initializeModel(for: assignedChat)
            
            if Task.isCancelled {
                await ejectModel(for: assignedChat)
                return
            }
            
            guard isModelInitialized(for: assignedChat) else {
                logger.error("Skipping \(model.displayName) because model initialization failed")
                await ejectModel(for: assignedChat)
                continue
            }
            
            selectedChatID = chat.id
            await sendPrompt("How to become a good developer", useRAG: false)
            
            guard let generatedChat = chats.first(where: { $0.id == chat.id }) else { return }
            await ejectModel(for: generatedChat)
            
            guard !Task.isCancelled else { return }
        }
        
        testAllModelsStatus = "Finished testing all models"
    }
    
    func assignModel(_ model: ModelFile, to chat: ChatConfiguration) async {
        guard model.isRunnableChatModel else {
            logger.info("\(model.fileName) cannot be selected as a chat model")
            return
        }
        
        let model = ggufTemplateEnrichedModel(await metadataEnrichedModel(model))
        var updated = chat
        updated.modelFileID = model.id
        updated.modelName = model.displayName
        updated.applyAutomaticTemplate(for: model)
        modelInitializationStates[chat.id] = .idle
        modelInitializationMessages[chat.id] = nil
        updateChat(updated)
    }
    
    /// Assigns a model and loads it right away when the previous one was loaded
    func switchModel(to model: ModelFile, in chat: ChatConfiguration) async {
        let wasInitialized = isModelInitialized(for: chat)
        await assignModel(model, to: chat)
        
        if wasInitialized {
            await initializeModel(for: chat)
        }
    }
    
    func deleteModel(_ model: ModelFile) {
        if let localURL = model.localURL, FileManager.default.fileExists(atPath: localURL.path()) {
            try? FileManager.default.removeItem(at: localURL)
        }
        
        modelFiles.removeAll { $0.id == model.id }
        deleteUnusedProjector(of: model)
        
        let downloadFileName = completeFileName(forPartialDownload: model)
        if downloadStates[downloadFileName]?.isDownloading != true {
            setDownloadState(nil, for: downloadFileName)
        }
        
        for index in chats.indices where chats[index].modelFileID == model.id {
            assignDefaultModel(toChatAt: index)
            chats[index].updatedAt = Date()
        }
        
        logger.info("Deleted \(model.fileName)")
        refreshDownloadCapacityErrorMessages()
        persistStatus()
    }
    
    /// Versions of a model share the file, so it stays until the last one is deleted
    private func deleteUnusedProjector(of model: ModelFile) {
        guard let fileName = catalogModel(for: completeFileName(forPartialDownload: model))?.projector?.fileName,
              let projector = modelFiles.first(where: { $0.fileName == fileName }),
              !modelFiles.contains(where: { catalogModel(for: completeFileName(forPartialDownload: $0))?.projector?.fileName == fileName }) else { return }
        
        deleteModel(projector)
    }
    
    func deleteAllModels() {
        let deletedModelIDs = Set(modelFiles.map(\.id))
        
        for localURL in Set(modelFiles.compactMap(\.localURL)) where FileManager.default.fileExists(atPath: localURL.path()) {
            try? FileManager.default.removeItem(at: localURL)
        }
        
        for model in modelFiles {
            setDownloadState(nil, for: model.fileName)
            setDownloadState(nil, for: completeFileName(forPartialDownload: model))
        }
        
        modelFiles.removeAll()
        
        for index in chats.indices {
            guard let modelFileID = chats[index].modelFileID, deletedModelIDs.contains(modelFileID) else { continue }
            
            chats[index].modelFileID = nil
            chats[index].modelName = "No model selected"
            chats[index].updatedAt = Date()
        }
        
        logger.info("Deleted all local models")
        refreshDownloadCapacityErrorMessages()
        persistStatus()
    }
    
    func clearMessages(in chat: ChatConfiguration) {
        guard let index = chats.firstIndex(where: { $0.id == chat.id }) else { return }
        typingTask?.cancel()
        typingTask = nil
        chats[index].messages.removeAll()
        chats[index].resetAutomaticTitle()
        chats[index].updatedAt = Date()
        deleteUnusedImages()
        persistStatus()
    }
    
    func sendPrompt(_ prompt: String, attachments: MessageAttachments = MessageAttachments(), useRAG: Bool) async {
        if let generationTask {
            generationTask.cancel()
            await generationTask.value
            self.generationTask = nil
        }
        
        let task = Task {
            await runPrompt(prompt, attachments: attachments, useRAG: useRAG)
        }
        
        generationTask = task
        await task.value
        generationTask = nil
    }
    
    /// Sends a prompt in place of an earlier message, dropping everything after it
    func resendPrompt(_ prompt: String, attachments: MessageAttachments, replacing messageID: UUID, in chat: ChatConfiguration) async {
        guard !isGenerating,
              let chatIndex = chats.firstIndex(where: { $0.id == chat.id }),
              canRunChat(chats[chatIndex]),
              let messageIndex = chats[chatIndex].messages.firstIndex(where: { $0.id == messageID }) else { return }
        
        let isEdited = chats[chatIndex].messages[messageIndex].text != prompt
        chats[chatIndex].messages.removeSubrange(messageIndex...)
        
        if isEdited, !chats[chatIndex].messages.contains(where: { $0.role == .user }) {
            chats[chatIndex].resetAutomaticTitle()
        }
        
        await sendPrompt(prompt, attachments: attachments, useRAG: false)
        deleteUnusedImages()
    }
    
    /// Saves the images of a draft, so a message can refer to them
    func savedAttachments(_ draft: DraftAttachments) -> MessageAttachments {
        let savedImages = draft.images.filter {
            do {
                try ChatImageStore.save($0.data, as: $0.id)
                return true
            } catch {
                logger.error("Unable to save an image: \(error.localizedDescription)")
                return false
            }
        }
        
        return MessageAttachments(imageNames: savedImages.map(\.id), documents: draft.documents)
    }
    
    func stopGenerating() {
        generationTask?.cancel()
        isGenerating = false
        startTypingTaskIfNeeded()
        persistStatus()
    }
    
    func setTypingAnimationEnabled(_ isEnabled: Bool) {
        typingAnimationEnabled = isEnabled
        UserDefaults.standard.set(isEnabled, forKey: AppStorageKey.typingAnimationEnabled)
        
        if isEnabled {
            startTypingTaskIfNeeded()
        } else {
            typingTask?.cancel()
            typingTask = nil
            finishPersistedTypingAnimations()
            persistStatus()
        }
    }
    
    /// Asks the chat's loaded model for a name, once it has nothing else to do
    private func generateTitle(for chat: ChatConfiguration) {
        guard let currentChat = chats.first(where: { $0.id == chat.id }),
              let message = currentChat.messageNeedingTitle else { return }
        
        titleTask = Task {
            let title = try? await inferenceEngine.title(for: message, chat: chat)
            
            // A canceled title is tried again after the next reply
            guard !Task.isCancelled,
                  let index = chats.firstIndex(where: { $0.id == chat.id }),
                  chats[index].titleSource == .automatic, chats[index].title == currentChat.title else { return }
            
            chats[index].title = title ?? currentChat.title
            chats[index].titleSource = .generated
            persistStatus()
        }
    }
    
    private func cancelTitle() async {
        titleTask?.cancel()
        await titleTask?.value
        titleTask = nil
    }
    
    private func runPrompt(_ prompt: String, attachments: MessageAttachments, useRAG: Bool) async {
        let trimmedPrompt = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedPrompt.isEmpty || !attachments.isEmpty, let chatIndex = currentChatIndex else { return }
        guard isModelReady(for: chats[chatIndex]) else {
            logger.info("Install or select a model before chatting")
            return
        }
        guard isInferenceBackendAvailable else {
            logger.error("\(InferenceEngineError.backendUnavailable.localizedDescription)")
            return
        }
        
        var userMessage = ChatMessage(role: .user, text: trimmedPrompt)
        userMessage.imageNames = attachments.imageNames.isEmpty ? nil : attachments.imageNames
        userMessage.documents = attachments.documents.isEmpty ? nil : attachments.documents
        chats[chatIndex].messages.append(userMessage)
        chats[chatIndex].applyAutomaticTitle()
        chats[chatIndex].updatedAt = Date()
        isGenerating = true
        persistStatus()
        defer {
            isGenerating = false
            isAskingForLocation = false
            finishLocationRequests()
            startTypingTaskIfNeeded()
            persistStatus()
        }
        
        let chatSnapshot = chats[chatIndex]
        var generationChat = chatSnapshot
        let modelFile = modelFiles.first { $0.id == chatSnapshot.modelFileID }
        generationChat.modelFileURL = modelFile?.localURL
        generationChat.projectorFileURL = modelFile.flatMap(projector)?.localURL
        let ragContext = useRAG || chatSnapshot.settings.rag.isEnabled ? ragIndexer.rankedContext(
            for: trimmedPrompt,
            documents: chatSnapshot.documents,
            maxCount: chatSnapshot.settings.rag.maxAnswerCount
        ) : []
        
        var assistantMessageID: UUID?
        
        do {
            if !ragContext.isEmpty {
                let contextText = ragContext.map { "\($0.title): \($0.text)" }.joined(separator: "\n\n")
                chats[chatIndex].messages.append(ChatMessage(role: .rag, text: contextText))
            }
            
            let assistantMessage = ChatMessage(role: .assistant, text: "", generationStartedAt: Date())
            assistantMessageID = assistantMessage.id
            chats[chatIndex].messages.append(assistantMessage)
            chats[chatIndex].updatedAt = Date()
            
            // Reloads the model when another chat replaced it or its context settings changed
            try await loadModel(for: generationChat)
            try Task.checkCancellation()
            
            try await writeReply(to: trimmedPrompt, messageID: assistantMessage.id, chat: generationChat, context: ragContext)
            
            completeMessageGeneration(assistantMessageID, in: chatSnapshot.id)
            updateChatTimestamp(chatSnapshot.id)
            logger.info("Generated streaming response")
            generateTitle(for: generationChat)
        } catch is CancellationError {
            completeMessageGeneration(assistantMessageID, in: chatSnapshot.id)
            updateChatTimestamp(chatSnapshot.id)
            logger.info("Stopped streaming response")
        } catch {
            completeMessageGeneration(assistantMessageID, in: chatSnapshot.id)
            updateLatestAssistantMessage(in: chatSnapshot.id, fallbackText: error.localizedDescription)
            logger.error("\(error.localizedDescription)")
        }
    }
    
    /// Streams a reply, searching the map in between when the model asks for it
    private func writeReply(to prompt: String, messageID: UUID, chat: ChatConfiguration, context: [RAGDocument]) async throws {
        let usesMaps = chat.settings.isMapsEnabled && supportsTools(chat)
        
        if chat.appleModel != nil {
            try await writeAppleReply(to: prompt, messageID: messageID, chat: chat, context: context, usesMaps: usesMaps)
            return
        }
        
        var searches: [MapSearch] = []
        var canSearch = usesMaps
        
        while true {
            var generationChat = chat
            generationChat.settings.isMapsEnabled = usesMaps
            
            if canSearch {
                generationChat.settings.prompt.systemPrompt += "\n\n" + MapTool.instructions
            }
            
            if !searches.isEmpty {
                var message = ChatMessage(role: .assistant, text: "")
                message.mapSearches = searches
                generationChat.messages.append(message)
            }
            
            var response = ""
            let responseStream = try await inferenceEngine.responseStream(for: prompt, chat: generationChat, context: context, searchMaps: nil)
            
            for try await partialResponse in responseStream {
                try Task.checkCancellation()
                response = partialResponse
                updateMessageTarget(messageID, in: chat.id, text: usesMaps ? MapTool.visibleText(of: response, isStreaming: true) : response)
                
                if canSearch, MapTool.closedRequest(in: response) != nil { break }
            }
            
            // A stopped stream ends without an error
            try Task.checkCancellation()
            guard usesMaps else { return }
            
            guard canSearch, let request = MapTool.request(in: response) else {
                updateMessageTarget(messageID, in: chat.id, text: MapTool.visibleText(of: response, isStreaming: false))
                return
            }
            
            // A repeated search means the model is stuck, so it has to answer with what it has
            guard !searches.contains(where: { $0.request == request }) else {
                canSearch = false
                continue
            }
            
            let search = MapSearch(request: request)
            showMapSearches(searches + [search], messageID: messageID, in: chat.id)
            searches = (searches + [search]).finishing(with: try await finishedMapSearch(search, messageID: messageID, in: chat.id))
            showMapSearches(searches, messageID: messageID, in: chat.id)
            canSearch = searches.count < Self.maximumMapSearchCount
        }
    }
    
    /// Apple's models search the map themselves while they write
    private func writeAppleReply(to prompt: String, messageID: UUID, chat: ChatConfiguration, context: [RAGDocument], usesMaps: Bool) async throws {
        let searchMaps: MapSearchHandler = { [weak self] in
            try await self?.searchMaps($0, messageID: messageID, in: chat.id)
        }
        let responseStream = try await inferenceEngine.responseStream(for: prompt, chat: chat, context: context, searchMaps: usesMaps ? searchMaps : nil)
        
        for try await partialResponse in responseStream {
            try Task.checkCancellation()
            updateMessageTarget(messageID, in: chat.id, text: partialResponse)
        }
    }
    
    private func searchMaps(_ request: MapSearchRequest, messageID: UUID, in chatID: UUID) async throws -> MapSearch? {
        let searches = mapSearches(of: messageID, in: chatID)
        
        // The model starts over when a conversation is too long, which repeats its searches
        if let search = searches.first(where: { $0.request == request && !$0.isPending }) {
            return search
        }
        
        guard searches.count < Self.maximumMapSearchCount else { return nil }
        
        let search = MapSearch(request: request)
        showMapSearches(searches + [search], messageID: messageID, in: chatID)
        let result = try await finishedMapSearch(search, messageID: messageID, in: chatID)
        
        // Read again, as the model can search for several things at once
        let updatedSearches = mapSearches(of: messageID, in: chatID).finishing(with: result)
        showMapSearches(updatedSearches, messageID: messageID, in: chatID)
        return result
    }
    
    private func mapSearches(of messageID: UUID, in chatID: UUID) -> [MapSearch] {
        chats.first { $0.id == chatID }?.messages.first { $0.id == messageID }?.mapSearches ?? []
    }
    
    /// Leaves the search without places when it fails, so the model can tell the user about it
    private func finishedMapSearch(_ search: MapSearch, messageID: UUID, in chatID: UUID) async throws -> MapSearch {
        do {
            let result: MapSearch
            
            if search.request.isNearUser {
                let location = try await userLocation(for: search, messageID: messageID, in: chatID)
                result = try await mapSearchService.results(for: search, around: location)
            } else {
                result = try await mapSearchService.results(for: search)
            }
            
            try Task.checkCancellation()
            return result
        } catch let error as LocationError {
            try Task.checkCancellation()
            logger.info("The user's location isn't available: \(String(describing: error))")
            var search = search
            search.locationState = error == .denied ? .denied : .unavailable
            return search
        } catch {
            try Task.checkCancellation()
            logger.error("Map search failed: \(error.localizedDescription)")
            return search
        }
    }
    
    /// Explains in the chat why the location is needed before the system asks for it
    private func userLocation(for search: MapSearch, messageID: UUID, in chatID: UUID) async throws -> CLLocation {
        if locationService.needsPermission {
            var waitingSearch = search
            waitingSearch.locationState = .requested
            replaceMapSearch(with: waitingSearch, messageID: messageID, in: chatID)
            
            // Another search may have opened the alert already
            if !isAskingForLocation {
                try await waitForLocationRequest()
            }
            
            defer { isAskingForLocation = false }
            // The card stays until the alert is answered, nothing is searched before that
            try await locationService.requestPermission()
            replaceMapSearch(with: search, messageID: messageID, in: chatID)
        }
        
        return try await locationService.currentLocation()
    }
    
    private func waitForLocationRequest() async throws {
        let (stream, continuation) = AsyncStream<Void>.makeStream()
        locationRequests.append(continuation)
        
        for await _ in stream { return }
        
        // The reply was stopped instead
        throw CancellationError()
    }
    
    func continueWithLocation() {
        guard !locationRequests.isEmpty else { return }
        isAskingForLocation = true
        locationRequests.forEach { $0.yield() }
        finishLocationRequests()
    }
    
    private func finishLocationRequests() {
        locationRequests.forEach { $0.finish() }
        locationRequests.removeAll()
    }
    
    private func replaceMapSearch(with search: MapSearch, messageID: UUID, in chatID: UUID) {
        let searches = mapSearches(of: messageID, in: chatID).map { $0.id == search.id ? search : $0 }
        showMapSearches(searches, messageID: messageID, in: chatID)
    }
    
    /// Shows the maps and clears the text, which was only written to ask for them
    private func showMapSearches(_ searches: [MapSearch], messageID: UUID, in chatID: UUID) {
        guard let chatIndex = chats.firstIndex(where: { $0.id == chatID }),
              let messageIndex = chats[chatIndex].messages.firstIndex(where: { $0.id == messageID }) else { return }
        
        var message = chats[chatIndex].messages[messageIndex]
        message.mapSearches = searches
        message.text = ""
        message.targetText = nil
        message.firstTokenAt = nil
        message.reasoningCompletedAt = nil
        chats[chatIndex].messages[messageIndex] = message
    }
    
    /// Why a tool can't be used in a chat, nil when it can
    func unavailabilityReason(of tool: ChatTool, in chat: ChatConfiguration) -> String? {
        guard supportsTools(chat) else { return "This model doesn't support tools" }
        
        return switch tool {
        case .map: chat.settings.isMapsEnabled ? nil : "Turned off in Chat Settings"
        }
    }
    
    func supportsTools(_ chat: ChatConfiguration) -> Bool {
        chat.appleModel != nil || modelFiles.first { $0.id == chat.modelFileID }?.supportsTools == true
    }
    
    func imageSupport(for chat: ChatConfiguration) -> ImageSupport {
        if let appleModel = chat.appleModel {
            return appleModel.supportsImages ? .ready : .unsupported
        }
        
        guard let model = modelFiles.first(where: { $0.id == chat.modelFileID }) else { return .unsupported }
        
        if projector(for: model) != nil {
            return .ready
        }
        
        return catalogModel(for: model.fileName)?.projector.map { .needsDownload($0) } ?? .unsupported
    }
    
    /// The file that lets a local model see images
    func projector(for model: ModelFile) -> ModelFile? {
        let projectors = modelFiles.filter { $0.isMultimodalProjector && $0.isAvailableLocally }
        
        if let catalogModel = catalogModel(for: model.fileName) {
            return projectors.first { $0.fileName == catalogModel.projector?.fileName }
        }
        
        return projectors
            .filter(model.matchesProjector)
            .max { $0.fileName.count < $1.fileName.count }
    }
    
    /// Shown before the download starts
    func downloadSize(of model: DownloadableModel) async -> Int? {
        try? await remoteFileSizeResolver.sizeBytes(for: model.url)
    }
    
    private func updateMessageTarget(_ messageID: UUID, in chatID: UUID, text: String) {
        guard let chatIndex = chats.firstIndex(where: { $0.id == chatID }),
              let messageIndex = chats[chatIndex].messages.firstIndex(where: { $0.id == messageID }) else { return }
        
        if typingAnimationEnabled {
            chats[chatIndex].messages[messageIndex].targetText = text
        } else {
            chats[chatIndex].messages[messageIndex].text = text
            chats[chatIndex].messages[messageIndex].targetText = nil
        }
        if !text.isEmpty, chats[chatIndex].messages[messageIndex].firstTokenAt == nil {
            chats[chatIndex].messages[messageIndex].firstTokenAt = Date()
        }
        if chats[chatIndex].messages[messageIndex].reasoningCompletedAt == nil {
            let reply = AssistantReply(text)
            
            if reply.reasoning != nil, !reply.answer.isEmpty {
                chats[chatIndex].messages[messageIndex].reasoningCompletedAt = Date()
            }
        }
        chats[chatIndex].updatedAt = Date()
        
        if typingAnimationEnabled {
            startTypingTaskIfNeeded()
        }
    }
    
    private func completeMessageGeneration(_ messageID: UUID?, in chatID: UUID) {
        guard let messageID else { return }
        guard let chatIndex = chats.firstIndex(where: { $0.id == chatID }),
              let messageIndex = chats[chatIndex].messages.firstIndex(where: { $0.id == messageID }) else { return }
        
        chats[chatIndex].messages[messageIndex].generationCompletedAt = Date()
        chats[chatIndex].updatedAt = Date()
    }
    
    private func updateLatestAssistantMessage(in chatID: UUID, fallbackText: String) {
        guard let chatIndex = chats.firstIndex(where: { $0.id == chatID }) else { return }
        
        if let messageIndex = chats[chatIndex].messages.lastIndex(where: { $0.role == .assistant }) {
            let existingText = chats[chatIndex].messages[messageIndex].text
            if typingAnimationEnabled {
                chats[chatIndex].messages[messageIndex].targetText = existingText.isEmpty ? fallbackText : existingText
            } else if existingText.isEmpty {
                chats[chatIndex].messages[messageIndex].text = fallbackText
                chats[chatIndex].messages[messageIndex].targetText = nil
            }
            
            if typingAnimationEnabled {
                startTypingTaskIfNeeded()
            }
        } else {
            chats[chatIndex].messages.append(ChatMessage(role: .assistant, text: fallbackText))
        }
        chats[chatIndex].updatedAt = Date()
    }
    
    private func updateChatTimestamp(_ chatID: UUID) {
        guard let chatIndex = chats.firstIndex(where: { $0.id == chatID }) else { return }
        chats[chatIndex].updatedAt = Date()
    }
    
    private func startTypingTaskIfNeeded() {
        guard typingAnimationEnabled else {
            finishPersistedTypingAnimations()
            persistStatus()
            return
        }
        
        guard typingTask == nil else { return }
        
        typingTask = Task { [weak self] in
            await self?.runTypingLoop()
        }
    }
    
    private func runTypingLoop() async {
        while !Task.isCancelled {
            guard let pendingMessageIndex = pendingTypingMessageIndex else {
                break
            }
            
            let chatIndex = pendingMessageIndex.chat
            let messageIndex = pendingMessageIndex.message
            let message = chats[chatIndex].messages[messageIndex]
            let targetText = message.targetText ?? message.text
            
            if message.text == targetText {
                if !isGenerating {
                    break
                }
                
                do {
                    try await Task.sleep(for: .milliseconds(40))
                } catch {
                    break
                }
                
                continue
            }
            
            if !targetText.hasPrefix(message.text) {
                let commonPrefixCount = commonPrefixCount(between: message.text, and: targetText)
                chats[chatIndex].messages[messageIndex].text = String(targetText.prefix(commonPrefixCount))
                continue
            }
            
            let remainingCount = targetText.count - message.text.count
            let step = switch remainingCount {
            case 25...: 4
            case 10...24: 2
            default: 1
            }
            
            chats[chatIndex].messages[messageIndex].text = String(targetText.prefix(min(message.text.count + step, targetText.count)))
            chats[chatIndex].updatedAt = Date()
            
            do {
                try await Task.sleep(for: .milliseconds(18))
            } catch {
                break
            }
        }
        
        typingTask = nil
        finishPersistedTypingAnimations()
        persistStatus()
    }
    
    private func commonPrefixCount(between lhs: String, and rhs: String) -> Int {
        zip(lhs, rhs)
            .prefix { $0 == $1 }
            .count
    }
    
    private var pendingTypingMessageIndex: (chat: Int, message: Int)? {
        for chatIndex in chats.indices {
            if let messageIndex = chats[chatIndex].messages.lastIndex(where: {
                $0.role == .assistant && $0.text != ($0.targetText ?? $0.text)
            }) {
                return (chatIndex, messageIndex)
            }
        }
        
        if isGenerating {
            for chatIndex in chats.indices {
                if let messageIndex = chats[chatIndex].messages.lastIndex(where: { $0.role == .assistant }) {
                    return (chatIndex, messageIndex)
                }
            }
        }
        
        return nil
    }
    
    private func finishPersistedTypingAnimations() {
        for chatIndex in chats.indices {
            for messageIndex in chats[chatIndex].messages.indices {
                if let targetText = chats[chatIndex].messages[messageIndex].targetText {
                    chats[chatIndex].messages[messageIndex].text = targetText
                    chats[chatIndex].messages[messageIndex].targetText = nil
                }
            }
        }
    }
    
    func importModel(from url: URL) {
        let destination = store.modelsURL.appending(path: url.lastPathComponent)
        do {
            let didAccess = url.startAccessingSecurityScopedResource()
            defer {
                if didAccess {
                    url.stopAccessingSecurityScopedResource()
                }
            }
            
            try store.ensureDirectories()
            if FileManager.default.fileExists(atPath: destination.path()) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.copyItem(at: url, to: destination)
            modelFiles.removeAll { $0.fileName == url.lastPathComponent || $0.fileName == "\(url.lastPathComponent).download" }
            var model = ModelFile(displayName: url.deletingPathExtension().lastPathComponent, fileName: url.lastPathComponent, localURL: destination, remoteURL: nil, quantization: ModelQuantization.value(from: url.lastPathComponent, fallback: "Local"), family: .llama, isMultimodalProjector: ModelFile.isMultimodalProjectorFileName(url.lastPathComponent))
            model.ggufPromptTemplate = GGUFPromptTemplateReader.promptTemplate(from: destination)
            modelFiles.append(model)
            logger.info("Imported \(model.fileName)")
            persistStatus()
        } catch {
            logger.error("\(error.localizedDescription)")
        }
    }
    
    func registerDownloadedModel(_ downloadableModel: DownloadableModel, localURL: URL) async {
        let metadata = try? await huggingFaceModelMetadata(for: downloadableModel)
        modelFiles.removeAll { $0.fileName == downloadableModel.fileName || $0.fileName == "\(downloadableModel.fileName).download" }
        let model = ModelFile(
            displayName: downloadableModel.family,
            fileName: downloadableModel.fileName,
            localURL: localURL,
            remoteURL: downloadableModel.url,
            quantization: downloadableModel.quantization,
            family: metadata?.inferenceKind ?? downloadableModel.inference,
            promptTemplate: metadata?.cardData?.promptTemplate,
            isMultimodalProjector: ModelFile.isMultimodalProjectorFileName(downloadableModel.fileName)
        )
        
        modelFiles.append(model)
        logger.info("Added \(downloadableModel.fileName)")
        refreshDownloadCapacityErrorMessages()
        persistStatus()
    }
    
    func download(_ model: DownloadableModel) async {
        guard !model.isMultimodalProjector || ModelCatalog.projector(for: model.fileName) != nil else {
            logger.info("\(model.fileName) is a projector-only file and cannot be downloaded")
            setDownloadState(
                DownloadState(downloadedBytes: 0, totalBytes: model.sizeBytes, isDownloading: false, errorMessage: "Projector-only files cannot be downloaded"),
                for: model.fileName
            )
            return
        }
        
        guard downloadStates[model.fileName]?.isDownloading != true else { return }
        
        if let catalogModel = catalogModel(for: model.fileName) {
            latestDownloadFileNames[catalogModel.fileName] = model.fileName
        }
        
        // Shown right away, as the system can take a while to start the download
        setDownloadState(DownloadState(totalBytes: model.sizeBytes, isDownloading: true), for: model.fileName)
        
#if os(iOS)
        if #available(iOS 26, *) {
            startContinuedProcessingDownload(model)
            return
        }
#endif
        
        _ = await performDownload(model, progress: nil)
    }
    
    private func startContinuedProcessingDownload(_ model: DownloadableModel) {
        BackgroundModelDownloadScheduler.shared.schedule(
            title: "Downloading Model",
            subtitle: model.family
        ) { [weak self] progress in
            await self?.performDownload(model, progress: progress) ?? false
        }
    }
    
    private func performDownload(_ model: DownloadableModel, progress: Progress?) async -> Bool {
        await refreshDownloadSize(for: model)
        let currentModel = downloadableModels.first { $0.fileName == model.fileName } ?? model
        
        let destination = store.modelsURL.appending(path: currentModel.fileName)
        let partialDestination = store.modelsURL.appending(path: "\(currentModel.fileName).download")
        
        do {
            logger.info("Downloading \(currentModel.fileName)")
            try store.ensureDirectories()
            let existingBytes = fileSize(for: partialDestination)
            updateDownloadCapacityErrorMessage(for: currentModel)
            if let errorMessage = downloadCapacityErrorMessages[currentModel.fileName] {
                setDownloadState(
                    DownloadState(downloadedBytes: existingBytes, totalBytes: currentModel.sizeBytes, isDownloading: false, errorMessage: errorMessage),
                    for: currentModel.fileName
                )
                return false
            }
            
            setDownloadState(
                DownloadState(downloadedBytes: existingBytes, totalBytes: currentModel.sizeBytes, isDownloading: true),
                for: currentModel.fileName
            )
            
            createPartialDownloadFileIfNeeded(at: partialDestination)
            refreshModelFilesFromDisk()
            try await downloadFile(from: currentModel.url, to: partialDestination, modelFileName: currentModel.fileName, progress: progress)
            
            if FileManager.default.fileExists(atPath: destination.path()) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.moveItem(at: partialDestination, to: destination)
            updateDownloadState(for: currentModel.fileName) {
                $0.isDownloading = false
            }
            await registerDownloadedModel(currentModel, localURL: destination)
            return true
        } catch {
            refreshModelFilesFromDisk()
            setDownloadState(
                DownloadState(downloadedBytes: fileSize(for: partialDestination), totalBytes: currentModel.sizeBytes, isDownloading: false, errorMessage: error.localizedDescription),
                for: currentModel.fileName
            )
            logger.error("\(error.localizedDescription)")
            return false
        }
    }
    
    func continueDownload(_ model: ModelFile) async {
        guard let downloadableModel = downloadableModel(forPartialDownload: model) else { return }
        await download(downloadableModel)
    }
    
    private func downloadFile(from url: URL, to destination: URL, modelFileName: String, progress: Progress?) async throws {
        let existingBytes = fileSize(for: destination)
        var request = URLRequest(url: url)
        if existingBytes > 0 {
            request.setValue("bytes=\(existingBytes)-", forHTTPHeaderField: "Range")
        }
        
        let delegate = ModelDataDownloadDelegate(destination: destination, existingBytes: existingBytes) { [weak self] downloadedBytes, totalBytes, bytesPerSecond in
            Task { @MainActor [weak self] in
                if let totalBytes {
                    progress?.totalUnitCount = Int64(totalBytes)
                }
                progress?.completedUnitCount = Int64(downloadedBytes)
                self?.updateDownloadProgress(
                    modelFileName: modelFileName,
                    downloadedBytes: downloadedBytes,
                    totalBytes: totalBytes,
                    bytesPerSecond: bytesPerSecond
                )
            }
        }
        
        let session = URLSession(configuration: .default, delegate: delegate, delegateQueue: nil)
        defer {
            session.invalidateAndCancel()
        }
        
        try await withTaskCancellationHandler {
            try await delegate.download(request, using: session)
        } onCancel: {
            session.invalidateAndCancel()
        }
    }
    
    private func updateDownloadProgress(modelFileName: String, downloadedBytes: Int, totalBytes: Int?, bytesPerSecond: Double?) {
        updateDownloadState(for: modelFileName) {
            $0.downloadedBytes = downloadedBytes
            $0.totalBytes = totalBytes
            $0.bytesPerSecond = bytesPerSecond
        }
    }
    
    private func setDownloadState(_ state: DownloadState?, for fileName: String) {
        downloadStates[fileName] = state
        downloadStateEntry(for: fileName).state = state
    }
    
    private func updateDownloadState(for fileName: String, update: (inout DownloadState) -> Void) {
        guard var state = downloadStates[fileName] else { return }
        update(&state)
        setDownloadState(state, for: fileName)
    }
    
    private func downloadableModel(forPartialDownload model: ModelFile) -> DownloadableModel? {
        let fileName = completeFileName(forPartialDownload: model)
        
        if let projector = ModelCatalog.projector(for: fileName) {
            return projector
        }
        
        if let catalogModel = catalogModel(for: fileName),
           let url = catalogModel.downloadURL(for: fileName) {
            return DownloadableModel(
                family: catalogModel.family,
                fileName: fileName,
                url: url,
                sourceURL: catalogModel.sourceURL,
                quantization: ModelQuantization.value(from: fileName),
                sizeBytes: nil,
                inference: catalogModel.inference
            )
        }
        
        guard let remoteURL = model.remoteURL else { return nil }
        return DownloadableModel(
            family: model.displayName,
            fileName: fileName,
            url: remoteURL,
            sourceURL: nil,
            quantization: model.quantization,
            sizeBytes: nil,
            inference: model.family
        )
    }
    
    private func completeFileName(forPartialDownload model: ModelFile) -> String {
        let downloadFileSuffix = ".download"
        return model.fileName.hasSuffix(downloadFileSuffix) ? String(model.fileName.dropLast(downloadFileSuffix.count)) : model.fileName
    }
    
    private func createPartialDownloadFileIfNeeded(at url: URL) {
        guard !FileManager.default.fileExists(atPath: url.path()) else { return }
        FileManager.default.createFile(atPath: url.path(), contents: nil)
    }
    
    private func refreshDownloadSize(for model: DownloadableModel) async {
        guard model.sizeBytes == nil,
              refreshingDownloadSizes.contains(model.fileName) == false else { return }
        
        refreshingDownloadSizes.insert(model.fileName)
        defer {
            refreshingDownloadSizes.remove(model.fileName)
        }
        
        do {
            let sizeBytes = try await remoteFileSizeResolver.sizeBytes(for: model.url)
            guard let index = downloadableModels.firstIndex(where: { $0.fileName == model.fileName }) else { return }
            downloadableModels[index].sizeBytes = sizeBytes
            updateDownloadCapacityErrorMessage(for: downloadableModels[index])
        } catch {
            logger.error("Unable to fetch size for \(model.fileName): \(error.localizedDescription)")
        }
    }
    
    private func updateDownloadCapacityErrorMessage(for model: DownloadableModel) {
        downloadCapacityErrorMessages[model.fileName] = resolvedDownloadCapacityErrorMessage(for: model)
    }
    
    private func refreshDownloadCapacityErrorMessages() {
        for model in downloadableModels {
            updateDownloadCapacityErrorMessage(for: model)
        }
    }
    
    private func remainingDownloadBytes(for model: DownloadableModel) -> Int64? {
        let currentModel = downloadableModels.first { $0.fileName == model.fileName } ?? model
        guard let sizeBytes = currentModel.sizeBytes else { return nil }
        let partialDestination = store.modelsURL.appending(path: "\(model.fileName).download")
        let existingBytes = fileSize(for: partialDestination)
        return Int64(max(sizeBytes - existingBytes, 0))
    }
    
    private func huggingFaceModelID(from url: URL) -> String? {
        guard url.host == "huggingface.co" else { return nil }
        
        let pathComponents = url.pathComponents
        guard pathComponents.count >= 3 else { return nil }
        
        return "\(pathComponents[1])/\(pathComponents[2])"
    }
    
    private func huggingFaceModelMetadata(for model: DownloadableModel) async throws -> HuggingFaceModelMetadata {
        try await huggingFaceModelMetadata(for: model.sourceURL ?? model.url)
    }
    
    private func huggingFaceModelMetadata(for url: URL) async throws -> HuggingFaceModelMetadata {
        guard let modelID = huggingFaceModelID(from: url) else {
            throw URLError(.unsupportedURL)
        }
        
        return try await huggingFaceModelMetadata(for: modelID)
    }
    
    private func huggingFaceModelMetadata(for modelID: String) async throws -> HuggingFaceModelMetadata {
        if let metadata = huggingFaceMetadataCache[modelID] {
            return metadata
        }
        
        guard let url = URL(string: "https://huggingface.co/api/models/\(modelID)?blobs=true") else {
            throw URLError(.badURL)
        }
        
        let (data, response) = try await URLSession.shared.data(from: url)
        guard let httpResponse = response as? HTTPURLResponse,
              200..<300 ~= httpResponse.statusCode else {
            throw URLError(.badServerResponse)
        }
        
        let metadata = try JSONDecoder().decode(HuggingFaceModelMetadata.self, from: data)
        huggingFaceMetadataCache[modelID] = metadata
        return metadata
    }
    
    private func downloadableModelVersion(from sibling: HuggingFaceModelSibling, model: DownloadableModel, modelID: String) -> DownloadableModel? {
        guard let repositoryURL = URL(string: "https://huggingface.co/\(modelID)/resolve/main") else { return nil }
        
        let url = repositoryURL.appending(path: sibling.rfilename).appending(queryItems: [
            URLQueryItem(name: "download", value: "true")
        ])
        
        return DownloadableModel(
            family: model.family,
            fileName: sibling.rfilename,
            url: url,
            sourceURL: model.sourceURL,
            quantization: ModelQuantization.value(from: sibling.rfilename),
            sizeBytes: sibling.resolvedSizeBytes,
            inference: model.inference
        )
    }
    
    private func metadataEnrichedModel(_ model: ModelFile) async -> ModelFile {
        guard let remoteURL = model.remoteURL,
              let metadata = try? await huggingFaceModelMetadata(for: remoteURL) else {
            return model
        }
        
        var enrichedModel = model
        enrichedModel.family = metadata.inferenceKind ?? model.family
        enrichedModel.promptTemplate = metadata.cardData?.promptTemplate ?? model.promptTemplate
        
        guard let index = modelFiles.firstIndex(where: { $0.id == model.id }) else {
            return enrichedModel
        }
        
        modelFiles[index] = enrichedModel
        persistStatus()
        return enrichedModel
    }
    
    private func ggufTemplateEnrichedModel(_ model: ModelFile) -> ModelFile {
        guard let localURL = model.localURL,
              let promptTemplate = GGUFPromptTemplateReader.promptTemplate(from: localURL) else {
            return model
        }
        
        var enrichedModel = model
        enrichedModel.ggufPromptTemplate = promptTemplate
        
        guard let index = modelFiles.firstIndex(where: { $0.id == model.id }) else {
            return enrichedModel
        }
        
        modelFiles[index] = enrichedModel
        persistStatus()
        return enrichedModel
    }
    
    private func fileSize(for url: URL) -> Int {
        guard
            let attributes = try? FileManager.default.attributesOfItem(atPath: url.path()),
            let fileSize = attributes[.size] as? NSNumber
        else {
            return 0
        }
        
        return fileSize.intValue
    }
    
    private var currentChatIndex: Int? {
        guard let selectedChatID else {
            return chats.indices.first
        }
        
        return chats.firstIndex {
            $0.id == selectedChatID
        }
    }
    
    private func refreshModelFilesFromDisk() {
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: store.modelsURL,
            includingPropertiesForKeys: [.fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else { return }
        
        let discovered = urls
            .filter { $0.pathExtension == "gguf" || $0.lastPathComponent.hasSuffix(".gguf.download") }
            .map(discoveredModelFile)
        
        modelFiles.removeAll { model in
            guard let localURL = model.localURL else { return false }
            return !FileManager.default.fileExists(atPath: localURL.path())
        }
        
        modelFiles.removeAll { $0.isPartialDownload == true }
        
        for model in discovered where !modelFiles.contains(where: { $0.localURL?.path() == model.localURL?.path() || $0.fileName == model.fileName }) {
            modelFiles.append(model)
        }
    }
    
    private func discoveredModelFile(from url: URL) -> ModelFile {
        let isPartialDownload = url.lastPathComponent.hasSuffix(".download")
        let completeFileName = isPartialDownload ? String(url.lastPathComponent.dropLast(".download".count)) : url.lastPathComponent
        let displayName = URL(filePath: completeFileName).deletingPathExtension().lastPathComponent
        let catalogModel = catalogModel(for: completeFileName)
        
        return ModelFile(
            displayName: (catalogModel ?? ModelCatalog.projector(for: completeFileName))?.family ?? displayName,
            fileName: url.lastPathComponent,
            localURL: url,
            remoteURL: catalogModel?.downloadURL(for: completeFileName),
            quantization: isPartialDownload ? "Partial" : ModelQuantization.value(from: completeFileName, fallback: "Local"),
            family: catalogModel?.inference ?? inferredInferenceKind(from: completeFileName),
            isMultimodalProjector: ModelFile.isMultimodalProjectorFileName(completeFileName),
            isPartialDownload: isPartialDownload
        )
    }
    
    private func normalizedModelFile(_ model: ModelFile) -> ModelFile {
        guard ModelFile.isMultimodalProjectorFileName(model.fileName), !model.isMultimodalProjector else {
            return model
        }
        
        var normalizedModel = model
        normalizedModel.isMultimodalProjector = true
        return normalizedModel
    }
    
    private func catalogModel(for fileName: String) -> DownloadableModel? {
        downloadableModels.first {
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
        if lowercasedFileName.localizedStandardContains("mixtral") { return .mixtral }
        if lowercasedFileName.localizedStandardContains("mistral") || lowercasedFileName.localizedStandardContains("ministral") { return .mistral }
        if lowercasedFileName.localizedStandardContains("nemotron") { return .nemotron }
        if lowercasedFileName.localizedStandardContains("lfm2") { return .lfm2 }
        if lowercasedFileName.localizedStandardContains("llava") { return .llava }
        if lowercasedFileName.localizedStandardContains("moondream") { return .moondream }
        if lowercasedFileName.localizedStandardContains("starcoder") { return .starcoder }
        if lowercasedFileName.localizedStandardContains("falcon") { return .falcon }
        
        return .llama
    }
    
    private func persistStatus() {
        do {
            try save()
        } catch {
            logger.error("\(error.localizedDescription)")
        }
    }
}

private struct HuggingFaceModelMetadata: Decodable {
    var tags: [String]
    var gguf: HuggingFaceGGUFMetadata?
    var cardData: HuggingFaceModelCardData?
    var siblings: [HuggingFaceModelSibling]
    
    nonisolated var inferenceKind: InferenceKind? {
        let values = [
            gguf?.architecture,
            cardData?.modelType,
            cardData?.modelName,
            cardData?.baseModel
        ] + tags
        
        return values.compactMap { $0 }.compactMap(Self.inferenceKind).first
    }
    
    private enum CodingKeys: String, CodingKey {
        case tags, gguf, cardData, siblings
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        tags = try container.decodeIfPresent([String].self, forKey: .tags) ?? []
        gguf = try container.decodeIfPresent(HuggingFaceGGUFMetadata.self, forKey: .gguf)
        cardData = try container.decodeIfPresent(HuggingFaceModelCardData.self, forKey: .cardData)
        siblings = try container.decodeIfPresent([HuggingFaceModelSibling].self, forKey: .siblings) ?? []
    }
    
    nonisolated private static func inferenceKind(from value: String) -> InferenceKind? {
        let lowercasedValue = value.lowercased()
        if lowercasedValue.localizedStandardContains("gemma") { return .gemma }
        if lowercasedValue.localizedStandardContains("deepseek") { return .deepseek }
        if lowercasedValue.localizedStandardContains("qwen") { return .qwen }
        if lowercasedValue.localizedStandardContains("gpt-oss") || lowercasedValue.localizedStandardContains("gptoss") { return .gptOSS }
        if lowercasedValue.localizedStandardContains("baichuan") { return .baichuan }
        if lowercasedValue.localizedStandardContains("phi") { return .phi }
        if lowercasedValue.localizedStandardContains("mixtral") { return .mixtral }
        if lowercasedValue.localizedStandardContains("mistral") || lowercasedValue.localizedStandardContains("ministral") { return .mistral }
        if lowercasedValue.localizedStandardContains("nemotron") { return .nemotron }
        if lowercasedValue.localizedStandardContains("lfm2") { return .lfm2 }
        if lowercasedValue.localizedStandardContains("llava") { return .llava }
        if lowercasedValue.localizedStandardContains("moondream") { return .moondream }
        if lowercasedValue.localizedStandardContains("starcoder") { return .starcoder }
        if lowercasedValue.localizedStandardContains("falcon") { return .falcon }
        if lowercasedValue.localizedStandardContains("gpt2") || lowercasedValue.localizedStandardContains("gpt-2") { return .gpt2 }
        if lowercasedValue.localizedStandardContains("llama") { return .llama }
        return nil
    }
}

private struct HuggingFaceModelSibling: Decodable {
    var rfilename: String
    var size: Int?
    var lfs: HuggingFaceModelSiblingLFS?
    
    var resolvedSizeBytes: Int? {
        size ?? lfs?.size
    }
}

private struct HuggingFaceModelSiblingLFS: Decodable {
    var size: Int?
}

private struct HuggingFaceGGUFMetadata: Decodable {
    var architecture: String?
    
    private enum CodingKeys: String, CodingKey {
        case architecture
    }
}

private struct HuggingFaceModelCardData: Decodable {
    var tags: [String]
    var baseModel: String?
    var modelName: String?
    var modelType: String?
    var promptTemplate: String?
    
    private enum CodingKeys: String, CodingKey {
        case tags,
             baseModel = "base_model",
             modelName = "model_name",
             modelType = "model_type",
             promptTemplate = "prompt_template"
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        tags = try container.decodeIfPresent([String].self, forKey: .tags) ?? []
        baseModel = try container.decodeIfPresent(String.self, forKey: .baseModel)
        modelName = try container.decodeIfPresent(String.self, forKey: .modelName)
        modelType = try container.decodeIfPresent(String.self, forKey: .modelType)
        promptTemplate = try container.decodeIfPresent(String.self, forKey: .promptTemplate)
    }
}

private final class ModelDataDownloadDelegate: NSObject, URLSessionDataDelegate {
    private static let progressUpdateInterval = 1.0
    private static let progressUpdateByteInterval = 16 * 1024 * 1024
    private static let speedUpdateInterval = 1.0
    
    private let destination: URL
    private let existingBytes: Int
    private let progressHandler: @Sendable (Int, Int?, Double?) -> Void
    private var continuation: CheckedContinuation<Void, Error>?
    private var fileHandle: FileHandle?
    private var downloadedBytes = 0
    private var totalBytes: Int?
    private var lastProgressUpdate = Date.distantPast
    private var lastProgressBytes = 0
    private var lastSpeedUpdate = Date.distantPast
    private var lastSpeedBytes = 0
    private var currentBytesPerSecond: Double?
    
    init(destination: URL, existingBytes: Int, progressHandler: @escaping @Sendable (Int, Int?, Double?) -> Void) {
        self.destination = destination
        self.existingBytes = existingBytes
        self.progressHandler = progressHandler
    }
    
    func download(_ request: URLRequest, using session: URLSession) async throws {
        try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            session.dataTask(with: request).resume()
        }
    }
    
    func urlSession(
        _ session: URLSession,
        dataTask: URLSessionDataTask,
        didReceive response: URLResponse,
        completionHandler: @escaping (URLSession.ResponseDisposition) -> Void
    ) {
        do {
            let effectiveExistingBytes = dataTask.responseSupportsPartialContent ? existingBytes : 0
            
            if effectiveExistingBytes == 0 {
                FileManager.default.createFile(atPath: destination.path(), contents: nil)
            }
            
            let handle = try FileHandle(forWritingTo: destination)
            
            if effectiveExistingBytes == 0 {
                try handle.truncate(atOffset: 0)
            } else {
                try handle.seekToEnd()
            }
            
            fileHandle = handle
            downloadedBytes = effectiveExistingBytes
            lastSpeedUpdate = Date()
            lastSpeedBytes = downloadedBytes
            currentBytesPerSecond = nil
            
            if response.expectedContentLength > 0 {
                totalBytes = effectiveExistingBytes + Int(response.expectedContentLength)
            }
            
            reportProgress(force: true)
            completionHandler(.allow)
        } catch {
            continuation?.resume(throwing: error)
            continuation = nil
            completionHandler(.cancel)
        }
    }
    
    func urlSession(
        _ session: URLSession,
        dataTask: URLSessionDataTask,
        didReceive data: Data
    ) {
        do {
            try fileHandle?.write(contentsOf: data)
            downloadedBytes += data.count
            reportProgress()
        } catch {
            dataTask.cancel()
            continuation?.resume(throwing: error)
            continuation = nil
        }
    }
    
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didCompleteWithError error: Error?
    ) {
        try? fileHandle?.close()
        
        fileHandle = nil
        reportProgress(force: true)
        
        if let error {
            continuation?.resume(throwing: error)
        } else {
            continuation?.resume()
        }
        
        continuation = nil
    }
    
    private func reportProgress(force: Bool = false) {
        let now = Date()
        let hasEnoughBytes = downloadedBytes - lastProgressBytes >= Self.progressUpdateByteInterval
        let hasEnoughTime = now.timeIntervalSince(lastProgressUpdate) >= Self.progressUpdateInterval
        
        guard force || hasEnoughBytes || hasEnoughTime else { return }
        
        let bytesPerSecond = downloadSpeed(at: now)
        lastProgressUpdate = now
        lastProgressBytes = downloadedBytes
        progressHandler(downloadedBytes, totalBytes, bytesPerSecond)
    }
    
    private func downloadSpeed(at date: Date) -> Double? {
        let elapsedTime = date.timeIntervalSince(lastSpeedUpdate)
        guard elapsedTime >= Self.speedUpdateInterval else { return currentBytesPerSecond }
        
        let downloadedByteCount = downloadedBytes - lastSpeedBytes
        guard downloadedByteCount > 0 else {
            lastSpeedUpdate = date
            lastSpeedBytes = downloadedBytes
            currentBytesPerSecond = nil
            return nil
        }
        
        let bytesPerSecond = Double(downloadedByteCount) / elapsedTime
        lastSpeedUpdate = date
        lastSpeedBytes = downloadedBytes
        currentBytesPerSecond = bytesPerSecond
        return bytesPerSecond
    }
}

private extension URLSessionTask {
    var responseSupportsPartialContent: Bool {
        guard let httpResponse = response as? HTTPURLResponse else { return false }
        return httpResponse.statusCode == 206
    }
}
