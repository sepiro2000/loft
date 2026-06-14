import Foundation

struct DesktopScanner: StorageScanner {
    let category: StorageCategory = .desktop

    func scan() async -> StorageReport {
        let root = FileManager.default.loftHomeSubdir("Desktop")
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
                    return "Modified \(formatter.string(from: date))"
                }
                return url.pathExtension.isEmpty ? "File" : url.pathExtension.uppercased() + " file"
            }
        )
    }
}
