import Foundation

struct TrashScanner: StorageScanner {
    let category: StorageCategory = .trash

    func scan() async -> StorageReport {
        let root = FileManager.default.loftHomeSubdir(".Trash")
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none

        return await ScannerHelpers.scanDirectChildren(
            of: [root],
            category: category,
            topLimit: 80,
            displayName: { $0.lastPathComponent },
            subtitle: { _, meta in
                if let date = meta.modifiedAt {
                    return "Trashed around \(formatter.string(from: date))"
                }
                return "In Trash"
            },
            cleanupHint: { _, _ in .userReview }
        )
    }
}
