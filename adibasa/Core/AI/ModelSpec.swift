import Foundation

/// Immutable artifact specification for the shipping on-device `AdibasaLM v3` model.
nonisolated enum AdibasaModelSpec {
    static let displayName = "Asisten AI Adibasa"
    static let subtitle = "Bahasa Jawa Ngoko Arekan • Offline"
    static let filename = "adibasa-gemma4-2.5b-v3-IQ4_XS-PLE4.gguf"
    static let downloadURL = URL(
        string: "https://huggingface.co/mozaldy/AdibasaLM/resolve/main/adibasa-gemma4-2.5b-v3-IQ4_XS-PLE4.gguf"
    )!
    static let expectedByteCount: Int64 = 1_380_011_936
    static let expectedSHA256 = "a4f4cb51c6264ff5dde1451a1c98fc0e7d0083ca42e4e56a7e764a871ac666ef"

    /// Minimum free disk space required before downloading (model size + 400 MB safety headroom).
    static let requiredFreeDiskBytes: Int64 = expectedByteCount + 400 * 1024 * 1024

    /// Ideal physical RAM threshold (6 GB). Devices below this still work with a graceful warning.
    static let recommendedRAMBytes: UInt64 = 6 * 1024 * 1024 * 1024

    static var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: expectedByteCount, countStyle: .file)
    }

    static var devicePhysicalRAMBytes: UInt64 {
        ProcessInfo.processInfo.physicalMemory
    }

    static var deviceRAMGigabytes: Double {
        Double(devicePhysicalRAMBytes) / Double(1024 * 1024 * 1024)
    }

    static var meetsRecommendedRAM: Bool {
        // iOS reports slightly under nominal 6 GB (e.g. ~5.5–5.8 GB usable on 6 GB iPhones).
        devicePhysicalRAMBytes >= UInt64(5.2 * 1024 * 1024 * 1024)
    }
}
