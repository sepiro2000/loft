import Foundation
import OSLog

enum ScanLogger {
    private static let logger = Logger(subsystem: "com.daangn.alden.Loft", category: "scan")

    static func info(_ message: String) {
        logger.info("\(message, privacy: .public)")
    }

    static func error(_ message: String) {
        logger.error("\(message, privacy: .public)")
    }

    static func dump(_ node: FileNode, indent: Int = 0, maxDepth: Int = 4) {
        let pad = String(repeating: "  ", count: indent)
        let kind = node.isDirectory ? "[DIR]" : "[FILE]"
        let size = ByteCountFormatter.string(fromByteCount: node.totalSize, countStyle: .file)
        print("\(pad)\(kind) \(node.name) — \(size) (\(node.fileCount) files)")
        guard indent < maxDepth else { return }
        for child in node.children.sorted(by: { $0.totalSize > $1.totalSize }).prefix(20) {
            dump(child, indent: indent + 1, maxDepth: maxDepth)
        }
    }
}
