import Foundation

struct MediaScanner: StorageScanner {
    let category: StorageCategory = .media

    func scan() async -> StorageReport {
        let home = FileManager.default
        let roots = [home.loftHomeSubdir("Music"), home.loftHomeSubdir("Movies")]
        return await ScannerHelpers.scanDirectChildren(
            of: roots,
            category: category,
            topLimit: 60,
            displayName: { url in
                let parent = url.deletingLastPathComponent().lastPathComponent
                return "\(parent)/\(url.lastPathComponent)"
            },
            subtitle: { url, _ in url.path }
        )
    }
}
