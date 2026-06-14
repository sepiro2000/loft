import Foundation

struct FileNode: Identifiable, Hashable {
    let id: URL
    let url: URL
    let name: String
    let isDirectory: Bool
    let size: Int64
    let modifiedAt: Date?
    let accessedAt: Date?
    let children: [FileNode]

    init(url: URL, name: String, isDirectory: Bool, size: Int64, modifiedAt: Date?, accessedAt: Date?, children: [FileNode]) {
        self.id = url
        self.url = url
        self.name = name
        self.isDirectory = isDirectory
        self.size = size
        self.modifiedAt = modifiedAt
        self.accessedAt = accessedAt
        self.children = children
    }

    var totalSize: Int64 {
        isDirectory ? children.reduce(0) { $0 + $1.totalSize } : size
    }

    var fileCount: Int {
        isDirectory ? children.reduce(0) { $0 + $1.fileCount } : 1
    }
}
