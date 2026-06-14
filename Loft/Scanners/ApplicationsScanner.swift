import Foundation

struct ApplicationsScanner: StorageScanner {
    let category: StorageCategory = .applications

    func scan() async -> StorageReport {
        let roots: [URL] = [
            URL(fileURLWithPath: "/Applications"),
            FileManager.default.loftHomeSubdir("Applications")
        ]
        return await ScannerHelpers.scanDirectChildren(
            of: roots,
            category: category,
            topLimit: 60,
            displayName: { url in
                let name = url.lastPathComponent
                return name.hasSuffix(".app") ? String(name.dropLast(4)) : name
            },
            subtitle: { url, _ in url.path },
            cleanupHint: { _, _ in nil },
            includeOnly: { url, meta in
                // Show .app bundles and any other directories (e.g. Utilities/).
                if meta.isDirectory { return true }
                return false
            }
        )
    }
}
