import Foundation

struct PhotosScanner: StorageScanner {
    let category: StorageCategory = .photos

    func scan() async -> StorageReport {
        let root = FileManager.default.loftHomeSubdir("Pictures")
        return await ScannerHelpers.scanDirectChildren(
            of: [root],
            category: category,
            topLimit: 60,
            displayName: { url in
                let name = url.lastPathComponent
                if name.hasSuffix(".photoslibrary") { return String(name.dropLast(".photoslibrary".count)) + " (Photo Library)" }
                return name
            },
            subtitle: { url, meta in
                if url.lastPathComponent.hasSuffix(".photoslibrary") {
                    return "Photos Library — includes originals, edits, thumbnails."
                }
                return meta.isDirectory ? "Folder" : "Image"
            }
        )
    }
}
