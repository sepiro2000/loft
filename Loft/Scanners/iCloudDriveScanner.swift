import Foundation

struct iCloudDriveScanner: StorageScanner {
    let category: StorageCategory = .iCloudDrive

    func scan() async -> StorageReport {
        let root = FileManager.default
            .homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs")
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none

        return await ScannerHelpers.scanDirectChildren(
            of: [root],
            category: category,
            topLimit: 80,
            displayName: { $0.lastPathComponent },
            subtitle: { url, meta in
                if let date = meta.modifiedAt {
                    return "Modified \(formatter.string(from: date)) · \(url.path)"
                }
                return url.path
            }
        )
    }
}
