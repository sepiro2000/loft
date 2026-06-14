import Foundation

/// Demystifies macOS's "System Data" category by enumerating the real sources that contribute.
struct SystemDataScanner: StorageScanner {
    let category: StorageCategory = .systemData

    func scan() async -> StorageReport {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let sources: [Source] = [
            // User-area system data
            Source(
                url: home.appendingPathComponent("Library/Caches"),
                label: "User caches (~/Library/Caches)",
                cleanupHint: .safeToDelete,
                expandChildren: true
            ),
            Source(
                url: home.appendingPathComponent("Library/Containers"),
                label: "App containers (~/Library/Containers)",
                cleanupHint: .userReview,
                expandChildren: false
            ),
            Source(
                url: home.appendingPathComponent("Library/Group Containers"),
                label: "App group containers",
                cleanupHint: .userReview,
                expandChildren: false
            ),
            Source(
                url: home.appendingPathComponent("Library/Application Support"),
                label: "User Application Support",
                cleanupHint: .userReview,
                expandChildren: false
            ),
            Source(
                url: home.appendingPathComponent("Library/Logs"),
                label: "User logs (~/Library/Logs)",
                cleanupHint: .safeToDelete,
                expandChildren: false
            ),
            // System-wide /Library (not /System/Library — that's sealed)
            Source(
                url: URL(fileURLWithPath: "/Library/Application Support"),
                label: "System Application Support (/Library)",
                cleanupHint: .userReview,
                expandChildren: false
            ),
            Source(
                url: URL(fileURLWithPath: "/Library/Caches"),
                label: "System caches (/Library/Caches)",
                cleanupHint: .safeToDelete,
                expandChildren: false
            ),
            Source(
                url: URL(fileURLWithPath: "/Library/Logs"),
                label: "System logs (/Library/Logs)",
                cleanupHint: .safeToDelete,
                expandChildren: false
            ),
            Source(
                url: URL(fileURLWithPath: "/Library/Extensions"),
                label: "Kernel extensions (/Library/Extensions)",
                cleanupHint: nil,
                expandChildren: false
            ),
            // /private/var (data volume, not sealed)
            Source(
                url: URL(fileURLWithPath: "/private/var/folders"),
                label: "System tmp (/private/var/folders)",
                cleanupHint: nil,
                expandChildren: false
            ),
            Source(
                url: URL(fileURLWithPath: "/private/var/db"),
                label: "System databases (/private/var/db)",
                cleanupHint: nil,
                expandChildren: false
            ),
            Source(
                url: URL(fileURLWithPath: "/private/var/log"),
                label: "System logs (/private/var/log)",
                cleanupHint: nil,
                expandChildren: false
            )
        ]

        var items: [StorageItem] = []
        var totalSize: Int64 = 0
        var totalCount: Int = 0
        var permissionDenied = false

        for source in sources {
            guard FileManager.default.fileExists(atPath: source.url.path) else { continue }
            let size: Int64
            let canRead: Bool
            do {
                _ = try FileManager.default.contentsOfDirectory(atPath: source.url.path)
                canRead = true
            } catch let error as NSError where error.code == NSFileReadNoPermissionError {
                permissionDenied = true
                canRead = false
            } catch {
                canRead = false
            }
            guard canRead else { continue }

            size = ScannerHelpers.totalAllocatedSize(of: source.url)
            guard size > 0 else { continue }

            items.append(StorageItem(
                url: source.url,
                displayName: source.label,
                size: size,
                category: category,
                isDirectory: true,
                subtitle: source.url.path,
                cleanupHint: source.cleanupHint
            ))
            totalSize += size
            totalCount += 1
        }

        items.sort { $0.size > $1.size }
        return StorageReport(
            category: category,
            topItems: items,
            totalSize: totalSize,
            totalItemCount: totalCount,
            permissionDenied: permissionDenied,
            scanError: nil
        )
    }

    private struct Source {
        let url: URL
        let label: String
        let cleanupHint: CleanupHint?
        let expandChildren: Bool
    }

    private func expandImmediateChildren(of root: URL, category: StorageCategory, hint: CleanupHint?) -> [StorageItem] {
        let children = (try? FileManager.default.contentsOfDirectory(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        )) ?? []
        var items: [StorageItem] = []
        for child in children {
            let isDir = (try? child.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
            let size = ScannerHelpers.sizeOfEntry(at: child)
            guard size > 1024 * 1024 else { continue }  // hide <1MB entries
            items.append(StorageItem(
                url: child,
                displayName: prettyName(for: child),
                size: size,
                category: category,
                isDirectory: isDir,
                subtitle: child.lastPathComponent,
                cleanupHint: hint
            ))
        }
        items.sort { $0.size > $1.size }
        return Array(items.prefix(40))
    }

    private func prettyName(for url: URL) -> String {
        let raw = url.lastPathComponent
        if let last = raw.split(separator: ".").last, !last.isEmpty, raw.contains(".") {
            return String(last)
        }
        return raw
    }
}
