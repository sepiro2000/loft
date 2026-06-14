import XCTest
@testable import Loft

final class DiskScannerTests: XCTestCase {
    var tmpRoot: URL!

    override func setUpWithError() throws {
        tmpRoot = FileManager.default.temporaryDirectory.appendingPathComponent("loft-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tmpRoot, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: tmpRoot)
    }

    func test_scan_returnsTreeWithCorrectFileCountAndStructure() async throws {
        try Data(repeating: 0x41, count: 10).write(to: tmpRoot.appendingPathComponent("a.txt"))
        let sub = tmpRoot.appendingPathComponent("sub")
        try FileManager.default.createDirectory(at: sub, withIntermediateDirectories: true)
        try Data(repeating: 0x42, count: 20).write(to: sub.appendingPathComponent("b.txt"))
        try Data(repeating: 0x43, count: 30).write(to: sub.appendingPathComponent("c.txt"))

        let scanner = DiskScanner()
        let root = try await scanner.scan(root: tmpRoot, progress: nil)

        XCTAssertTrue(root.isDirectory)
        XCTAssertEqual(root.fileCount, 3)
        XCTAssertEqual(root.children.count, 2)
        // totalFileAllocatedSize rounds up to block boundaries (~4KB each), so totalSize is non-zero
        // but not exactly 60. Exact-math coverage lives in FileNodeTests.
        XCTAssertGreaterThan(root.totalSize, 0)
    }

    func test_scan_emptyDirectoryReturnsEmptyChildren() async throws {
        let scanner = DiskScanner()
        let root = try await scanner.scan(root: tmpRoot, progress: nil)
        XCTAssertEqual(root.children.count, 0)
        XCTAssertEqual(root.fileCount, 0)
        XCTAssertEqual(root.totalSize, 0)
    }

    func test_scan_emitsProgressEvents() async throws {
        // 250 files so we cross the 200-file emission threshold at least once.
        for i in 0..<250 {
            try Data(repeating: UInt8(i % 256), count: 4).write(to: tmpRoot.appendingPathComponent("f\(i).bin"))
        }

        let (stream, continuation) = AsyncStream<ScanProgress>.makeStream()

        async let collect: [ScanProgress] = {
            var collected: [ScanProgress] = []
            for await event in stream { collected.append(event) }
            return collected
        }()

        let scanner = DiskScanner()
        _ = try await scanner.scan(root: tmpRoot, progress: continuation)
        let events = await collect

        XCTAssertFalse(events.isEmpty, "expected at least one progress event for 250 files")
        XCTAssertTrue(events.contains { $0.filesSeen == 200 })
    }
}
