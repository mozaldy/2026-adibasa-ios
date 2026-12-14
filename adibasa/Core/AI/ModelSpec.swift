import Foundation

/// Immutable artifact specification for the shipping on-device `AdibasaLM v3` model.
nonisolated enum AdibasaModelSpec {
    static let filename = "adibasa-gemma4-2.5b-v3-IQ4_XS-PLE4.gguf"
    static let downloadURL = URL(
        string: "https://huggingface.co/mozaldy/AdibasaLM/resolve/main/adibasa-gemma4-2.5b-v3-IQ4_XS-PLE4.gguf"
    )!
    static let expectedByteCount: Int64 = 1_380_011_936
    static let expectedSHA256 = "a4f4cb51c6264ff5dde1451a1c98fc0e7d0083ca42e4e56a7e764a871ac666ef"

    /// Minimum free disk space required before downloading (model size + 400 MB safety headroom).
    static let requiredFreeDiskBytes: Int64 = expectedByteCount + 400 * 1024 * 1024

    static var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: expectedByteCount, countStyle: .file)
    }
}
