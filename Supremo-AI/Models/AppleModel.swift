import Foundation
import FoundationModels

/// The models that come with Apple Intelligence, which need no download
enum AppleModel: String, CaseIterable, Identifiable {
    case onDevice, privateCloudCompute
    
    // Chats refer to their model by ID, so these must never change
    private static let onDeviceID = UUID(uuid: (0xA9, 0x91, 0xE0, 0x00, 0x00, 0x00, 0x40, 0x00, 0x80, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x01))
    private static let privateCloudComputeID = UUID(uuid: (0xA9, 0x91, 0xE0, 0x00, 0x00, 0x00, 0x40, 0x00, 0x80, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x02))
    
    /// Shared so views follow its availability and quota
    static let cloudModel = PrivateCloudComputeLanguageModel()
    
    init?(id: UUID?) {
        guard let model = Self.allCases.first(where: { $0.id == id }) else { return nil }
        self = model
    }
    
    var id: UUID {
        switch self {
        case .onDevice: Self.onDeviceID
        case .privateCloudCompute: Self.privateCloudComputeID
        }
    }
    
    var name: String {
        switch self {
        case .onDevice: "Apple Foundation Model"
        case .privateCloudCompute: "Private Cloud Compute"
        }
    }
    
    var location: String {
        switch self {
        case .onDevice: "On device"
        case .privateCloudCompute: "Apple servers"
        }
    }
    
    var summary: String {
        switch self {
        case .onDevice: "Built into the system, works offline"
        case .privateCloudCompute: "A larger model on Apple servers. Needs internet and has a daily limit"
        }
    }
    
    var systemImage: String {
        switch self {
        case .onDevice: "apple.intelligence"
        case .privateCloudCompute: "cloud"
        }
    }
    
    var supportsReasoning: Bool {
        self == .privateCloudCompute
    }
    
    var supportsImages: Bool {
        languageModel.capabilities.contains(.vision)
    }
    
    var languageModel: any LanguageModel {
        switch self {
        case .onDevice: SystemLanguageModel.default
        case .privateCloudCompute: Self.cloudModel
        }
    }
    
    var isAvailable: Bool {
        unavailabilityReason == nil
    }
    
    var unavailabilityReason: String? {
        switch self {
        case .onDevice: onDeviceUnavailabilityReason
        case .privateCloudCompute: cloudUnavailabilityReason
        }
    }
    
    private var onDeviceUnavailabilityReason: String? {
        switch SystemLanguageModel.default.availability {
        case .available: nil
        case .unavailable(.deviceNotEligible): "This device doesn't support Apple Intelligence"
        case .unavailable(.appleIntelligenceNotEnabled): "Turn on Apple Intelligence in Settings to use this model"
        case .unavailable(.modelNotReady): "The model is still being prepared by the system, try again later"
        case .unavailable: "Apple Intelligence is unavailable"
        }
    }
    
    private var cloudUnavailabilityReason: String? {
#if targetEnvironment(simulator)
        "Private Cloud Compute doesn't work in the simulator"
#else
        switch Self.cloudModel.availability {
        case .available: nil
        case .unavailable(.deviceNotEligible): "This device doesn't support Private Cloud Compute"
        case .unavailable(.systemNotReady): "Private Cloud Compute isn't ready, check that Apple Intelligence is turned on"
        case .unavailable: "Private Cloud Compute is unavailable"
        }
#endif
    }
}
