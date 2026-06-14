import Foundation

struct DocumentsScanner: StorageScanner {
    let category: StorageCategory = .documents

    func scan() async -> StorageReport {
        let root = FileManager.default.loftHomeSubdir("Documents")
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none

        return await ScannerHelpers.scanDirectChildren(
            of: [root],
            category: category,
            topLimit: 80,
            displayName: { $0.lastPathComponent },
            subtitle: { url, meta in
                let kind = meta.isDirectory ? "Folder" : url.pathExtension.isEmpty ? "File" : url.pathExtension.uppercased() + " file"
                if let date = meta.modifiedAt {
                    return "\(kind) · modified \(formatter.string(from: date))"
                }
                return kind
            }
        )
    }
}
