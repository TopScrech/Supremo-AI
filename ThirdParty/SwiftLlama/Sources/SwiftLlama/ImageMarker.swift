import llama

public enum ImageMarker {
    /// Stands for an image in a prompt
    public static let text = String(cString: mtmd_default_marker())
}
