import Foundation

extension ModelFile {
    /// Lets the system's models be picked like downloaded ones. These are never saved with the local files
    init(_ appleModel: AppleModel) {
        self.init(
            id: appleModel.id,
            displayName: appleModel.name,
            fileName: "",
            quantization: appleModel.location,
            family: .apple
        )
    }
    
    var appleModel: AppleModel? {
        AppleModel(id: id)
    }
}
