import Foundation

/// Shared utilities for scanners — fast recursive sizing and "list direct children" patterns.
enum ScannerHelpers {

    /// Fast recursive sum of all leaf-file allocated sizes under `root`.
    /// Does NOT skip package descendants — bundles (.app, .photoslibrary) contribute their real on-disk size.
    static func totalAllocatedSize(of root: URL) -> Int64 {
        guard FileManager.default.fileExists(atPath: root.path) else { return 0 }
        let keys: [URLResourceKey] = [.totalFileAllocatedSizeKey, .fileSizeKey, .isDirectoryKey]
        guard let enumerator = FileManager.default.enumerator(
            at: root,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles]
        ) else { return 0 }

        var total: Int64 = 0
        for case let url as URL in enumerator {
            let values = try? url.resourceValues(forKeys: Set(keys))
            if values?.isDirectory == true { continue }
            let size = values?.totalFileAllocatedSize ?? values?.fileSize ?? 0
            total += Int64(size)
        }
        return total
    }

    /// File-or-directory size: bytes for files, recursive sum for directories.
    static func sizeOfEntry(at url: URL) -> Int64 {
        let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .totalFileAllocatedSizeKey, .fileSizeKey])
        if values?.isDirectory == true {
            return totalAllocatedSize(of: url)
        }
        return Int64(values?.totalFileAllocatedSize ?? values?.fileSize ?? 0)
    }

    /// Builds a per-item report by listing direct children of one or more roots, sizing each, and sorting by size.
    /// `topLimit` controls how many top items are surfaced for display; the total counts every item scanned.
    static func scanDirectChildren(
        of roots: [URL],
        category: StorageCategory,
        topLimit: Int = 50,
        displayName: (URL) -> String = { $0.lastPathComponent },
        subtitle: (URL, ChildMeta) -> String? = { _, _ in nil },
        cleanupHint: (URL, ChildMeta) -> CleanupHint? = { _, _ in nil },
        includeOnly: (URL, ChildMeta) -> Bool = { _, _ in true }
    ) async -> StorageReport {
        var items: [StorageItem] = []
        var totalSize: Int64 = 0
        var totalCount: Int = 0
        var permissionDenied = false
        var scanError: String? = nil

        for root in roots {
            guard FileManager.default.fileExists(atPath: root.path) else { continue }
            let children: [URL]
            do {
                children = try FileManager.default.contentsOfDirectory(
                    at: root,
                    includingPropertiesForKeys: [
                        .isDirectoryKey, .contentModificationDateKey, .contentAccessDateKey,
                        .totalFileAllocatedSizeKey, .fileSizeKey
                    ],
                    options: [.skipsHiddenFiles]
                )
            } catch let error as NSError where error.code == NSFileReadNoPermissionError {
                permissionDenied = true
                continue
            } catch {
                scanError = error.localizedDescription
                continue
            }

            for child in children {
                let values = try? child.resourceValues(forKeys: [
                    .isDirectoryKey, .contentModificationDateKey, .contentAccessDateKey
                ])
                let meta = ChildMeta(
                    isDirectory: values?.isDirectory ?? false,
                    modifiedAt: values?.contentModificationDate,
                    accessedAt: values?.contentAccessDate
                )
                guard includeOnly(child, meta) else { continue }

                let size = sizeOfEntry(at: child)
                totalSize += size
                totalCount += 1

                items.append(StorageItem(
                    url: child,
                    displayName: displayName(child),
                    size: size,
                    category: category,
                    isDirectory: meta.isDirectory,
                    lastModified: meta.modifiedAt,
                    lastAccessed: meta.accessedAt,
                    subtitle: subtitle(child, meta),
                    children: nil,
                    cleanupHint: cleanupHint(child, meta)
                ))
            }
        }

        items.sort { $0.size > $1.size }
        let topItems = Array(items.prefix(topLimit))

        return StorageReport(
            category: category,
            topItems: topItems,
            totalSize: totalSize,
            totalItemCount: totalCount,
            permissionDenied: permissionDenied,
            scanError: scanError
        )
    }

    struct ChildMeta {
        let isDirectory: Bool
        let modifiedAt: Date?
        let accessedAt: Date?
    }
}

extension FileManager {
    func loftHomeURL() -> URL { homeDirectoryForCurrentUser }
    func loftHomeSubdir(_ subPath: String) -> URL {
        loftHomeURL().appendingPathComponent(subPath)
    }
}
