import Foundation
import Combine
import CryptoKit
import os

private let packLog = Logger(subsystem: "org.grooveline.headliner", category: "pack")

/// Manages the on-demand chapters 3-12 career media pack hosted on Cloudflare R2 behind the
/// Grooveline Worker ticket gate (`/headliner/api/pack-ticket` and `/headliner/pack/<name>`).
///
/// - In `BUNDLE_ALL_CONTENT` builds (CI simulator shots, unsigned sideloads), every file is
///   already inside the `.app` bundle and this class is a permanent `.ready` no-op.
/// - In App Store / TestFlight builds, chapters 1-2 (~64 MB) ship inside the app so they work
///   immediately offline; chapters 3-12 (~284 MiB / 437 files) download once after purchase into
///   `Application Support/HeadlinerPack/` (excluded from iCloud backup), chapter 3 first.
final class CareerPack: ObservableObject {
    static let baseURL = URL(string: "https://grooveline.org/headliner")!
    static let estimatedDownloadMB = 284

    #if BUNDLE_ALL_CONTENT
    static let isBundled = true
    #else
    static let isBundled = false
    #endif

    enum State: Equatable {
        case ready
        case needed
        case downloading
        case paused
        case failed(String)
    }

    struct Manifest: Codable {
        let schema: Int
        let pack: String
        let firstPaidChapter: Int
        let generatedFrom: String
        let totalBytes: Int64
        let files: [FileEntry]

        struct FileEntry: Codable, Hashable {
            let path: String
            let bytes: Int64
            let chapter: Int
            let sha256: String
            let key: String
            let type: String

            var objectName: String {
                key.hasPrefix("pack/") ? String(key.dropFirst(5)) : key
            }
        }
    }

    private struct TicketResponse: Codable {
        let ticket: String
        let expiresAt: Double
    }

    private enum PackError: LocalizedError {
        case noTransaction
        case notEntitled
        case rateLimited
        case serverUnavailable
        case unauthorized
        case hashMismatch(String)
        case http(Int)

        var errorDescription: String? {
            switch self {
            case .noTransaction:
                return "Tap UNLOCK (free in TestFlight) or Restore Purchase first."
            case .notEntitled:
                return "Purchase not verified yet. Tap Restore Purchase and try again."
            case .rateLimited:
                return "Too many download requests right now. Try again in a bit."
            case .serverUnavailable:
                return "Download server is temporarily unavailable. Try again shortly."
            case .unauthorized:
                return "Download session expired. Tap Try Again to resume."
            case .hashMismatch:
                return "A downloaded file was corrupted. Tap Try Again to resume."
            case .http(let code):
                return "Download failed (HTTP \(code)). Tap Try Again to resume."
            }
        }
    }

    /// Persistent offline storage directory excluded from iCloud/iTunes backup.
    static let storageRoot: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("HeadlinerPack", isDirectory: true)
    }()

    private static var manifestFileURL: URL {
        storageRoot.appendingPathComponent("installed-manifest.json")
    }
    private static var verifiedFileURL: URL {
        storageRoot.appendingPathComponent("verified.json")
    }

    @Published private(set) var state: State
    @Published private(set) var downloadedBytes: Int64 = 0
    @Published private(set) var totalBytes: Int64 = 298_000_000
    @Published private(set) var completedFiles = 0
    @Published private(set) var totalFiles = 437
    @Published private(set) var downloadedChapters: Set<Int> = []

    private var manifest: Manifest?
    private var verified: [String: String] = [:]
    private var downloadTask: Task<Void, Never>?

    var isReady: Bool { Self.isBundled || state == .ready }

    var progress: Double {
        guard totalBytes > 0 else { return 0 }
        return min(1, max(0, Double(downloadedBytes) / Double(totalBytes)))
    }

    var remainingMB: Int {
        let rem = max(Int64(0), totalBytes - downloadedBytes)
        return max(1, Int((Double(rem) / 1_048_576.0).rounded()))
    }

    var downloadedMB: Int {
        Int((Double(downloadedBytes) / 1_048_576.0).rounded())
    }

    var totalMB: Int {
        max(1, Int((Double(totalBytes) / 1_048_576.0).rounded()))
    }

    init() {
        if Self.isBundled {
            self.state = .ready
            return
        }
        self.state = .needed
        loadLocalState()
    }

    /// True when `chapter` has all of its required media available on device.
    func isChapterReady(_ chapter: Int) -> Bool {
        if Self.isBundled || chapter < Store.firstPaidChapter { return true }
        if state == .ready { return true }
        return downloadedChapters.contains(chapter)
    }

    /// Starts or resumes downloading chapters 3-12 (chapter 3 first, then 4..12).
    @MainActor
    func startDownload(store: Store) {
        guard !Self.isBundled else { return }
        guard state != .downloading else { return }
        guard let txID = store.transactionID else {
            state = .failed(PackError.noTransaction.localizedDescription)
            return
        }
        let envHint = store.transactionEnvironment
        state = .downloading

        downloadTask?.cancel()
        downloadTask = Task { [weak self] in
            guard let self else { return }
            await self.runDownload(transactionID: txID, environment: envHint)
        }
    }

    @MainActor
    func pause() {
        downloadTask?.cancel()
        downloadTask = nil
        if state == .downloading {
            state = .paused
        }
    }

    // MARK: - Local State

    private func loadLocalState() {
        let fm = FileManager.default
        if let data = try? Data(contentsOf: Self.verifiedFileURL),
           let map = try? JSONDecoder().decode([String: String].self, from: data) {
            verified = map
        }
        if let data = try? Data(contentsOf: Self.manifestFileURL),
           let saved = try? JSONDecoder().decode(Manifest.self, from: data) {
            manifest = saved
            recomputeProgress(using: saved, fileManager: fm)
            if completedFiles == saved.files.count && !saved.files.isEmpty {
                state = .ready
            }
        }
    }

    private func recomputeProgress(using manifest: Manifest, fileManager fm: FileManager = .default) {
        totalFiles = manifest.files.count
        totalBytes = manifest.totalBytes
        var doneBytes: Int64 = 0
        var doneCount = 0
        var missingByChapter: [Int: Int] = [:]
        var seenChapters: Set<Int> = []

        for file in manifest.files {
            seenChapters.insert(file.chapter)
            let dest = Self.storageRoot.appendingPathComponent(file.path)
            if verified[file.path] == file.sha256, fm.fileExists(atPath: dest.path) {
                doneBytes += file.bytes
                doneCount += 1
            } else {
                missingByChapter[file.chapter, default: 0] += 1
            }
        }

        downloadedBytes = doneBytes
        completedFiles = doneCount
        var ready: Set<Int> = []
        for ch in Store.firstPaidChapter...12 {
            // A chapter's own crate may reference earlier chapters too, so mark chapter `ch`
            // ready only once all paid chapters up through `ch` have zero missing files.
            let upToReady = (Store.firstPaidChapter...ch).allSatisfy { (missingByChapter[$0] ?? 0) == 0 }
            if upToReady && !seenChapters.isEmpty {
                ready.insert(ch)
            }
        }
        downloadedChapters = ready
    }

    private func persistVerified() {
        Self.ensureStorageRoot()
        if let data = try? JSONEncoder().encode(verified) {
            try? data.write(to: Self.verifiedFileURL, options: .atomic)
            Self.excludeFromBackup(Self.verifiedFileURL)
        }
    }

    // MARK: - Download Engine

    @MainActor
    private func runDownload(transactionID: String, environment: String?) async {
        Self.ensureStorageRoot()
        let ticketBox = TicketBox(transactionID: transactionID, environment: environment)

        do {
            // 1. Fetch manifest using a single session ticket.
            let manifestData = try await Self.fetchPackBytes(objectName: "manifest.json", ticketBox: ticketBox)
            let remoteManifest = try JSONDecoder().decode(Manifest.self, from: manifestData)
            try manifestData.write(to: Self.manifestFileURL, options: .atomic)
            Self.excludeFromBackup(Self.manifestFileURL)

            manifest = remoteManifest
            recomputeProgress(using: remoteManifest)

            let fm = FileManager.default
            let pending = remoteManifest.files
                .filter { file in
                    let dest = Self.storageRoot.appendingPathComponent(file.path)
                    return !(verified[file.path] == file.sha256 && fm.fileExists(atPath: dest.path))
                }
                .sorted { ($0.chapter, $0.path) < ($1.chapter, $1.path) }

            if pending.isEmpty {
                state = .ready
                packLog.info("career pack already complete (\(remoteManifest.files.count, privacy: .public) files)")
                return
            }

            packLog.info("career pack downloading \(pending.count, privacy: .public) files")

            // 2. Bounded concurrent download (max 4 simultaneous files, chapter 3 first).
            let maxConcurrency = 4
            var nextIndex = 0
            var persistCounter = 0

            try await withThrowingTaskGroup(of: Manifest.FileEntry.self) { group in
                func enqueueNext() {
                    guard nextIndex < pending.count else { return }
                    let entry = pending[nextIndex]
                    nextIndex += 1
                    group.addTask {
                        try await Self.downloadAndVerify(entry: entry, ticketBox: ticketBox)
                        return entry
                    }
                }

                for _ in 0..<min(maxConcurrency, pending.count) {
                    enqueueNext()
                }

                while let finished = try await group.next() {
                    try Task.checkCancellation()
                    verified[finished.path] = finished.sha256
                    persistCounter += 1
                    recomputeProgress(using: remoteManifest)
                    if persistCounter % 8 == 0 || nextIndex >= pending.count {
                        persistVerified()
                    }
                    enqueueNext()
                }
            }

            persistVerified()
            recomputeProgress(using: remoteManifest)
            if completedFiles == remoteManifest.files.count {
                state = .ready
                packLog.info("career pack complete: \(remoteManifest.files.count, privacy: .public) files verified")
            } else {
                state = .paused
            }
        } catch is CancellationError {
            persistVerified()
            state = .paused
        } catch let error as PackError {
            persistVerified()
            packLog.error("career pack error: \(error.localizedDescription, privacy: .public)")
            state = .failed(error.localizedDescription)
        } catch {
            persistVerified()
            if (error as NSError).code == NSURLErrorCancelled {
                state = .paused
            } else {
                packLog.error("career pack network error: \(error.localizedDescription, privacy: .public)")
                state = .failed("Network interrupted. Tap Try Again to resume.")
            }
        }
    }

    // MARK: - Ticket & File Helpers (off MainActor)

    private actor TicketBox {
        let transactionID: String
        let environment: String?
        private var cachedToken: String?
        private var expiresAt: Date = .distantPast

        init(transactionID: String, environment: String?) {
            self.transactionID = transactionID
            self.environment = environment
        }

        func token(forceRefresh: Bool = false) async throws -> String {
            if !forceRefresh, let cachedToken, expiresAt > Date().addingTimeInterval(60) {
                return cachedToken
            }
            let url = CareerPack.baseURL.appendingPathComponent("api/pack-ticket")
            var req = URLRequest(url: url)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            var payload: [String: String] = ["transactionId": transactionID]
            if let environment { payload["environment"] = environment }
            req.httpBody = try JSONSerialization.data(withJSONObject: payload)

            let (data, response) = try await URLSession.shared.data(for: req)
            guard let http = response as? HTTPURLResponse else { throw PackError.serverUnavailable }
            switch http.statusCode {
            case 200:
                let decoded = try JSONDecoder().decode(TicketResponse.self, from: data)
                cachedToken = decoded.ticket
                expiresAt = Date(timeIntervalSince1970: decoded.expiresAt)
                return decoded.ticket
            case 403: throw PackError.notEntitled
            case 429: throw PackError.rateLimited
            case 502, 503: throw PackError.serverUnavailable
            default: throw PackError.http(http.statusCode)
            }
        }
    }

    private static func fetchPackBytes(objectName: String, ticketBox: TicketBox) async throws -> Data {
        for attempt in 0..<2 {
            let token = try await ticketBox.token(forceRefresh: attempt > 0)
            let url = baseURL.appendingPathComponent("pack").appendingPathComponent(objectName)
            var req = URLRequest(url: url)
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            let (data, response) = try await URLSession.shared.data(for: req)
            guard let http = response as? HTTPURLResponse else { throw PackError.serverUnavailable }
            if http.statusCode == 200 { return data }
            if http.statusCode == 401 && attempt == 0 { continue }
            if http.statusCode == 401 { throw PackError.unauthorized }
            if http.statusCode == 429 { throw PackError.rateLimited }
            if http.statusCode == 502 || http.statusCode == 503 { throw PackError.serverUnavailable }
            throw PackError.http(http.statusCode)
        }
        throw PackError.unauthorized
    }

    private static func downloadAndVerify(entry: Manifest.FileEntry, ticketBox: TicketBox) async throws {
        var lastError: Error = PackError.serverUnavailable
        for attempt in 0..<3 {
            try Task.checkCancellation()
            do {
                let token = try await ticketBox.token(forceRefresh: attempt > 0)
                let url = baseURL.appendingPathComponent("pack").appendingPathComponent(entry.objectName)
                var req = URLRequest(url: url)
                req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

                let (tempURL, response) = try await URLSession.shared.download(for: req)
                defer { try? FileManager.default.removeItem(at: tempURL) }
                guard let http = response as? HTTPURLResponse else { throw PackError.serverUnavailable }

                if http.statusCode == 401 {
                    lastError = PackError.unauthorized
                    if attempt < 2 { continue }
                    throw PackError.unauthorized
                }
                if http.statusCode == 429 { throw PackError.rateLimited }
                if http.statusCode == 502 || http.statusCode == 503 { throw PackError.serverUnavailable }
                guard http.statusCode == 200 else { throw PackError.http(http.statusCode) }

                let digest = try sha256Hex(of: tempURL)
                guard digest == entry.sha256 else {
                    lastError = PackError.hashMismatch(entry.path)
                    continue
                }

                let dest = storageRoot.appendingPathComponent(entry.path)
                let dir = dest.deletingLastPathComponent()
                let fm = FileManager.default
                try fm.createDirectory(at: dir, withIntermediateDirectories: true)
                if fm.fileExists(atPath: dest.path) {
                    try fm.removeItem(at: dest)
                }
                try fm.moveItem(at: tempURL, to: dest)
                excludeFromBackup(dest)
                return
            } catch is CancellationError {
                throw CancellationError()
            } catch let e as PackError {
                switch e {
                case .notEntitled, .rateLimited:
                    throw e
                default:
                    lastError = e
                }
            } catch {
                lastError = error
            }
            if attempt < 2 {
                try? await Task.sleep(nanoseconds: UInt64(500_000_000 * (attempt + 1)))
            }
        }
        throw lastError
    }

    private static func sha256Hex(of fileURL: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let chunk = try handle.read(upToCount: 65_536), !chunk.isEmpty {
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private static func ensureStorageRoot() {
        let fm = FileManager.default
        if !fm.fileExists(atPath: storageRoot.path) {
            try? fm.createDirectory(at: storageRoot, withIntermediateDirectories: true)
        }
        excludeFromBackup(storageRoot)
    }

    private static func excludeFromBackup(_ url: URL) {
        var mutable = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? mutable.setResourceValues(values)
    }
}
