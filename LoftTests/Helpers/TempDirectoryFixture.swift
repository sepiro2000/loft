import Foundation

final class TempDirectoryFixture {
    let root: URL

    init() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("loft-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    deinit {
        try? FileManager.default.removeItem(at: root)
    }

    @discardableResult
    func writeFile(_ name: String, bytes: Int, in subdir: String? = nil) throws -> URL {
        let dirURL: URL
        if let subdir {
            dirURL = root.appendingPathComponent(subdir)
            try FileManager.default.createDirectory(at: dirURL, withIntermediateDirectories: true)
        } else {
            dirURL = root
        }
        let fileURL = dirURL.appendingPathComponent(name)
        try Data(repeating: 0x41, count: bytes).write(to: fileURL)
        return fileURL
    }

    @discardableResult
    func makeDirectory(_ relativePath: String) throws -> URL {
        let url = root.appendingPathComponent(relativePath)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
