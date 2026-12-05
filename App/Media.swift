import Foundation

/// Resolves game media files: bundled resources first (chapters 1-2, menus, or everything in a
/// `BUNDLE_ALL_CONTENT` build), then the downloaded career pack in `Application Support/HeadlinerPack/`.
enum Media {
    private static let packDirs = ["Tracks", "Art", "Story", "Lessons", "Fonts"]

    /// Finds a media resource by name and extension. Checks `Bundle.main` first, then the
    /// downloaded career pack (checking `subdirectory` first when provided).
    static func url(forResource name: String, withExtension ext: String, subdirectory: String? = nil) -> URL? {
        if let bundled = Bundle.main.url(forResource: name, withExtension: ext) {
            return bundled
        }
        #if BUNDLE_ALL_CONTENT
        return nil
        #else
        let fileName = "\(name).\(ext)"
        let root = CareerPack.storageRoot
        let fm = FileManager.default
        if let subdirectory {
            let candidate = root.appendingPathComponent(subdirectory, isDirectory: true).appendingPathComponent(fileName)
            if fm.fileExists(atPath: candidate.path) { return candidate }
        }
        for dir in packDirs where dir != subdirectory {
            let candidate = root.appendingPathComponent(dir, isDirectory: true).appendingPathComponent(fileName)
            if fm.fileExists(atPath: candidate.path) { return candidate }
        }
        return nil
        #endif
    }
}
