import Foundation

actor OperationLogger {
    private let logFileURL: URL
    private let isoFormatter: ISO8601DateFormatter

    init(logFileURL: URL? = nil) {
        if let logFileURL {
            self.logFileURL = logFileURL
        } else {
            let logsDir = FileManager.default
                .homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Logs/Loft")
            self.logFileURL = logsDir.appendingPathComponent("operations.log")
        }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        self.isoFormatter = formatter
    }

    struct TrashLogItem: Sendable {
        let url: URL
        let size: Int64
        init(url: URL, size: Int64) {
            self.url = url
            self.size = size
        }
    }

    func logTrash(category: StorageCategory, succeeded: [TrashLogItem], failed: [(URL, Error)]) async {
        let timestamp = isoFormatter.string(from: Date())
        let totalBytes = succeeded.reduce(Int64(0)) { $0 + $1.size }
        var lines: [String] = []
        lines.append("\(timestamp) trash category=\(category.rawValue) succeeded=\(succeeded.count) failed=\(failed.count) bytes=\(totalBytes)")
        for item in succeeded {
            let pretty = ByteCountFormatter.string(fromByteCount: item.size, countStyle: .file)
            lines.append("  + \(item.url.path) (\(pretty))")
        }
        for (url, error) in failed {
            lines.append("  - \(url.path) (\(error.localizedDescription))")
        }
        let payload = (lines.joined(separator: "\n") + "\n").data(using: .utf8) ?? Data()
        append(payload)
    }

    private func append(_ data: Data) {
        let directory = logFileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        if FileManager.default.fileExists(atPath: logFileURL.path) {
            if let handle = try? FileHandle(forWritingTo: logFileURL) {
                defer { try? handle.close() }
                _ = try? handle.seekToEnd()
                try? handle.write(contentsOf: data)
            }
        } else {
            try? data.write(to: logFileURL)
        }
    }
}
