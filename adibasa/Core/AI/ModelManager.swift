import CryptoKit
import Foundation

/// Manages on-demand delivery, resumable download, SHA-256 verification, storage checks,
/// and `#if DEBUG` sideload detection for `AdibasaLM v3`.
@Observable
final class ModelManager: NSObject {
    enum State: Equatable {
        case notInstalled
        case downloading(progress: Double, bytesWritten: Int64, totalBytes: Int64)
        case paused(progress: Double, bytesWritten: Int64, totalBytes: Int64)
        case verifying(progress: Double)
        case ready(url: URL, source: InstallSource)
        case failed(message: String)

        var isReady: Bool {
            if case .ready = self { return true }
            return false
        }

        var isDownloading: Bool {
            if case .downloading = self { return true }
            return false
        }

        var isBusy: Bool {
            switch self {
            case .downloading, .verifying: return true
            default: return false
            }
        }
    }

    enum InstallSource: Equatable {
        case downloaded
        case sideloaded
    }

    private(set) var state: State = .notInstalled
    private(set) var freeDiskBytes: Int64 = 0

    private var downloadSession: URLSession?
    private var activeTask: URLSessionDownloadTask?
    private var resumeData: Data?
    var canResume: Bool { resumeData != nil }
    private let fileManager = FileManager.default

    override init() {
        super.init()
        let config = URLSessionConfiguration.default
        config.waitsForConnectivity = true
        config.allowsExpensiveNetworkAccess = true
        config.allowsConstrainedNetworkAccess = true
        self.downloadSession = URLSession(configuration: config, delegate: self, delegateQueue: nil)
        refreshStatus()
    }

    var installedModelURL: URL? {
        if case .ready(let url, _) = state {
            return url
        }
        return nil
    }

    var installedFileSizeBytes: Int64? {
        guard let url = installedModelURL,
              let attrs = try? fileManager.attributesOfItem(atPath: url.path),
              let size = attrs[.size] as? NSNumber else {
            return nil
        }
        return size.int64Value
    }

    var modelsDirectoryURL: URL {
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("Models", isDirectory: true)
    }

    var managedModelFileURL: URL {
        modelsDirectoryURL.appendingPathComponent(AdibasaModelSpec.filename)
    }

    var sideloadModelFileURL: URL {
        let docs = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("Models", isDirectory: true)
            .appendingPathComponent(AdibasaModelSpec.filename)
    }

    func refreshStatus() {
        refreshFreeDiskSpace()

        // 1. Check standard Application Support/Models installation
        if isValidModelFile(at: managedModelFileURL) {
            excludeFromBackup(url: managedModelFileURL)
            state = .ready(url: managedModelFileURL, source: .downloaded)
            return
        }

        // 2. Check #if DEBUG sideloaded copies (Documents/Models/ or Mac dev path on Simulator)
        #if DEBUG
        if isValidModelFile(at: sideloadModelFileURL) {
            state = .ready(url: sideloadModelFileURL, source: .sideloaded)
            return
        }
        #if targetEnvironment(simulator)
        let devCopy = URL(fileURLWithPath: "/Users/zaldy/projects/AdibasaLM/models/\(AdibasaModelSpec.filename)")
        if isValidModelFile(at: devCopy) {
            state = .ready(url: devCopy, source: .sideloaded)
            return
        }
        #endif
        #endif

        if !state.isBusy {
            if case .paused = state { return }
            if case .failed = state { return }
            state = .notInstalled
        }
    }

    func refreshFreeDiskSpace() {
        let home = URL(fileURLWithPath: NSHomeDirectory())
        if let values = try? home.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
           let capacity = values.volumeAvailableCapacityForImportantUsage {
            freeDiskBytes = capacity
        }
    }

    // MARK: - Download Lifecycle

    func startDownload() {
        guard !state.isBusy else { return }
        refreshFreeDiskSpace()

        if isValidModelFile(at: managedModelFileURL) {
            state = .ready(url: managedModelFileURL, source: .downloaded)
            return
        }

        if freeDiskBytes > 0 && freeDiskBytes < AdibasaModelSpec.requiredFreeDiskBytes {
            let missing = AdibasaModelSpec.requiredFreeDiskBytes - freeDiskBytes
            let size = ByteCountFormatter.string(fromByteCount: missing, countStyle: .file)
            state = .failed(message: "Kosongkan \(size) lagi di iPhone ini, lalu coba lagi.")
            return
        }

        guard let session = downloadSession else { return }
        ensureModelsDirectoryExists()

        let task: URLSessionDownloadTask
        if let resumeData {
            task = session.downloadTask(withResumeData: resumeData)
            self.resumeData = nil
        } else {
            task = session.downloadTask(with: AdibasaModelSpec.downloadURL)
        }

        activeTask = task
        state = .downloading(progress: 0, bytesWritten: 0, totalBytes: AdibasaModelSpec.expectedByteCount)
        task.resume()
    }

    func pauseDownload() {
        guard let task = activeTask else { return }
        let currentProgress: Double
        let currentWritten: Int64
        let currentTotal: Int64
        if case .downloading(let p, let w, let t) = state {
            currentProgress = p
            currentWritten = w
            currentTotal = t
        } else {
            currentProgress = 0
            currentWritten = 0
            currentTotal = AdibasaModelSpec.expectedByteCount
        }

        task.cancel { [weak self] data in
            Task { @MainActor [weak self] in
                guard let self, self.activeTask === task else { return }
                self.resumeData = data
                self.activeTask = nil
                if data != nil {
                    self.state = .paused(
                        progress: currentProgress,
                        bytesWritten: currentWritten,
                        totalBytes: currentTotal
                    )
                } else {
                    self.state = .failed(message: "Unduhan tidak bisa dijeda. Silakan unduh ulang.")
                }
            }
        }
    }

    func cancelDownload() {
        activeTask?.cancel()
        activeTask = nil
        resumeData = nil
        state = .notInstalled
    }

    func deleteDownloadedModel() throws {
        guard case .ready(_, .downloaded) = state else { return }
        if fileManager.fileExists(atPath: managedModelFileURL.path) {
            try fileManager.removeItem(at: managedModelFileURL)
        }
        refreshFreeDiskSpace()
        refreshStatus()
    }

    // MARK: - Helpers

    private func isValidModelFile(at url: URL) -> Bool {
        guard fileManager.fileExists(atPath: url.path),
              let attrs = try? fileManager.attributesOfItem(atPath: url.path),
              let size = attrs[.size] as? NSNumber else {
            return false
        }
        return size.int64Value == AdibasaModelSpec.expectedByteCount
    }

    private func ensureModelsDirectoryExists() {
        if !fileManager.fileExists(atPath: modelsDirectoryURL.path) {
            try? fileManager.createDirectory(at: modelsDirectoryURL, withIntermediateDirectories: true)
        }
        excludeFromBackup(url: modelsDirectoryURL)
    }

    private func excludeFromBackup(url: URL) {
        var mutableURL = url
        var resourceValues = URLResourceValues()
        resourceValues.isExcludedFromBackup = true
        try? mutableURL.setResourceValues(resourceValues)
    }

    private func finalizeDownloadedFile(from temporaryURL: URL) {
        ensureModelsDirectoryExists()
        let stagingURL = modelsDirectoryURL.appendingPathComponent("\(AdibasaModelSpec.filename).partial")
        try? fileManager.removeItem(at: stagingURL)

        do {
            try fileManager.moveItem(at: temporaryURL, to: stagingURL)
        } catch {
            Task { @MainActor in
                self.activeTask = nil
                self.state = .failed(message: "Unduhan belum tersimpan. Periksa ruang kosong di iPhone, lalu coba lagi.")
            }
            return
        }

        activeTask = nil
        state = .verifying(progress: 0)

        let targetURL = managedModelFileURL
        Task.detached(priority: .userInitiated) { [weak self] in
            guard let self else { return }
            do {
                let hash = try Self.computeSHA256(for: stagingURL) { fraction in
                    Task { @MainActor in
                        guard case .verifying = self.state else { return }
                        self.state = .verifying(progress: fraction)
                    }
                }
                guard hash.lowercased() == AdibasaModelSpec.expectedSHA256.lowercased() else {
                    try? FileManager.default.removeItem(at: stagingURL)
                    await MainActor.run { [weak self] in
                        self?.state = .failed(message: "File unduhan tidak lengkap atau rusak. Silakan coba unduh lagi.")
                    }
                    return
                }

                try? FileManager.default.removeItem(at: targetURL)
                try FileManager.default.moveItem(at: stagingURL, to: targetURL)
                var mutableTarget = targetURL
                var rv = URLResourceValues()
                rv.isExcludedFromBackup = true
                try? mutableTarget.setResourceValues(rv)

                await MainActor.run { [weak self] in
                    self?.refreshFreeDiskSpace()
                    self?.state = .ready(url: targetURL, source: .downloaded)
                }
            } catch {
                try? FileManager.default.removeItem(at: stagingURL)
                await MainActor.run { [weak self] in
                    self?.state = .failed(message: "Unduhan tidak bisa dibuka. Coba unduh ulang.")
                }
            }
        }
    }

    nonisolated static func computeSHA256(
        for fileURL: URL,
        onProgress: (@Sendable (Double) -> Void)? = nil
    ) throws -> String {
        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }

        let totalSize = (try? FileManager.default.attributesOfItem(atPath: fileURL.path)[.size] as? NSNumber)?.int64Value ?? 0
        var hasher = SHA256()
        let chunkSize = 4 * 1024 * 1024
        var processed: Int64 = 0

        while true {
            let chunk: Data? = autoreleasepool {
                try? handle.read(upToCount: chunkSize)
            }
            guard let chunk, !chunk.isEmpty else { break }
            hasher.update(data: chunk)
            processed += Int64(chunk.count)
            if totalSize > 0 {
                onProgress?(min(1.0, Double(processed) / Double(totalSize)))
            }
        }

        let digest = hasher.finalize()
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}

// MARK: - URLSessionDownloadDelegate

extension ModelManager: URLSessionDownloadDelegate {
    nonisolated func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        let expected = totalBytesExpectedToWrite > 0 ? totalBytesExpectedToWrite : AdibasaModelSpec.expectedByteCount
        let fraction = min(1.0, max(0.0, Double(totalBytesWritten) / Double(expected)))
        Task { @MainActor [weak self] in
            guard self?.activeTask === downloadTask else { return }
            self?.state = .downloading(
                progress: fraction,
                bytesWritten: totalBytesWritten,
                totalBytes: expected
            )
        }
    }

    nonisolated func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        // Must move the temporary file synchronously before returning from this delegate method!
        let fileManager = FileManager.default
        let tempCopy = fileManager.temporaryDirectory.appendingPathComponent("adibasa-dl-\(UUID().uuidString).gguf")
        do {
            try fileManager.moveItem(at: location, to: tempCopy)
            Task { @MainActor [weak self] in
                guard self?.activeTask === downloadTask else {
                    try? FileManager.default.removeItem(at: tempCopy)
                    return
                }
                self?.finalizeDownloadedFile(from: tempCopy)
            }
        } catch {
            Task { @MainActor [weak self] in
                guard self?.activeTask === downloadTask else { return }
                self?.activeTask = nil
                self?.state = .failed(message: "Unduhan belum tersimpan. Periksa ruang kosong di iPhone, lalu coba lagi.")
            }
        }
    }

    nonisolated func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didCompleteWithError error: Error?
    ) {
        guard let error else { return }
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled {
            return
        }
        let savedResume = nsError.userInfo[NSURLSessionDownloadTaskResumeData] as? Data
        Task { @MainActor [weak self] in
            guard let self, self.activeTask === task else { return }
            self.activeTask = nil
            if let savedResume {
                self.resumeData = savedResume
            }
            self.state = .failed(message: "Unduhan terputus. Periksa koneksi internet, lalu coba lagi.")
        }
    }
}
