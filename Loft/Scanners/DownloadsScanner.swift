import Foundation

struct DownloadsScanner: StorageScanner {
    let category: StorageCategory = .downloads
    let staleAgeSeconds: TimeInterval

    init(staleAgeSeconds: TimeInterval = 30 * 24 * 3600) {
        self.staleAgeSeconds = staleAgeSeconds
    }

    func scan() async -> StorageReport {
        let root = FileManager.default.loftHomeSubdir("Downloads")
        let cutoff = Date(timeIntervalSinceNow: -staleAgeSeconds)
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none

        return await ScannerHelpers.scanDirectChildren(
            of: [root],
            category: category,
            topLimit: 80,
            displayName: { $0.lastPathComponent },
            subtitle: { url, meta in
                let ref = meta.accessedAt ?? meta.modifiedAt
                if let ref {
                    let prefix = ref < cutoff ? "Stale — last seen" : "Last seen"
                    return "\(prefix) \(formatter.string(from: ref))"
                }
                return url.pathExtension.isEmpty ? "File" : url.pathExtension.uppercased() + " file"
            },
            cleanupHint: { _, meta in
                let ref = meta.accessedAt ?? meta.modifiedAt
                if let ref, ref < cutoff { return .userReview }
                return nil
            }
        )
    }
}
