import Foundation

extension ChatConfiguration {
    var appleModel: AppleModel? {
        AppleModel(id: modelFileID)
    }
    
    var supportsThinkingSwitch: Bool {
        appleModel?.supportsReasoning ?? settings.supportsThinkingSwitch
    }
}
