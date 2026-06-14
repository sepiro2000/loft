import Foundation

actor DiskScanner {
    enum ScanError: Error {
        case rootNotADirectory(URL)
    }

    private static let resourceKeys: Set<URLResourceKey> = [
        .isDirectoryKey,
        .totalFileAllocatedSizeKey,
        .fileSizeKey,
        .contentModificationDateKey,
        .contentAccessDateKey,
        .nameKey
    ]

    func scan(root: URL, progress: AsyncStream<ScanProgress>.Continuation?) async throws -> FileNode {
        let resolved = root.resolvingSymlinksInPath()
        let values = try resolved.resourceValues(forKeys: Self.resourceKeys)
        guard values.isDirectory == true else {
            throw ScanError.rootNotADirectory(resolved)
        }

        var counter = Counter()
        let node = try walk(url: resolved, counter: &counter, progress: progress)
        progress?.finish()
        return node
    }

    private struct Counter {
        var files: Int = 0
        var bytes: Int64 = 0
    }

    private func walk(url: URL, counter: inout Counter, progress: AsyncStream<ScanProgress>.Continuation?) throws -> FileNode {
        let values = try url.resourceValues(forKeys: Self.resourceKeys)
        let name = values.name ?? url.lastPathComponent
        let isDir = values.isDirectory ?? false
        let modified = values.contentModificationDate
        let accessed = values.contentAccessDate

        guard isDir else {
            let size = Int64(values.totalFileAllocatedSize ?? values.fileSize ?? 0)
            counter.files += 1
            counter.bytes += size
            if counter.files % 200 == 0 {
                progress?.yield(ScanProgress(filesSeen: counter.files, bytesSeen: counter.bytes, currentPath: url.path))
            }
            return FileNode(url: url, name: name, isDirectory: false, size: size, modifiedAt: modified, accessedAt: accessed, children: [])
        }

        var children: [FileNode] = []
        let contents: [URL]
        do {
            contents = try FileManager.default.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: Array(Self.resourceKeys),
                options: [.skipsHiddenFiles, .skipsPackageDescendants]
            )
        } catch {
            return FileNode(url: url, name: name, isDirectory: true, size: 0, modifiedAt: modified, accessedAt: accessed, children: [])
        }

        for child in contents {
            do {
                children.append(try walk(url: child, counter: &counter, progress: progress))
            } catch {
                continue
            }
        }
        return FileNode(url: url, name: name, isDirectory: true, size: 0, modifiedAt: modified, accessedAt: accessed, children: children)
    }
}
