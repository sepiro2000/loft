import Foundation

struct MailScanner: StorageScanner {
    let category: StorageCategory = .mail

    func scan() async -> StorageReport {
        let root = FileManager.default.loftHomeSubdir("Library/Mail")
        return await ScannerHelpers.scanDirectChildren(
            of: [root],
            category: category,
            topLimit: 30,
            displayName: { $0.lastPathComponent },
            subtitle: { url, _ in url.path }
        )
    }
}
