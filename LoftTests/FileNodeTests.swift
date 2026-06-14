import XCTest
@testable import Loft

final class FileNodeTests: XCTestCase {
    func test_totalSize_sumsLeafSizes() {
        let leafA = FileNode(url: URL(fileURLWithPath: "/tmp/a"), name: "a", isDirectory: false, size: 100, modifiedAt: nil, accessedAt: nil, children: [])
        let leafB = FileNode(url: URL(fileURLWithPath: "/tmp/b"), name: "b", isDirectory: false, size: 250, modifiedAt: nil, accessedAt: nil, children: [])
        let dir = FileNode(url: URL(fileURLWithPath: "/tmp"), name: "tmp", isDirectory: true, size: 0, modifiedAt: nil, accessedAt: nil, children: [leafA, leafB])
        XCTAssertEqual(dir.totalSize, 350)
    }

    func test_totalSize_emptyDirectoryIsZero() {
        let dir = FileNode(url: URL(fileURLWithPath: "/tmp/empty"), name: "empty", isDirectory: true, size: 0, modifiedAt: nil, accessedAt: nil, children: [])
        XCTAssertEqual(dir.totalSize, 0)
    }

    func test_fileCount_countsLeavesRecursively() {
        let leaf = FileNode(url: URL(fileURLWithPath: "/tmp/a"), name: "a", isDirectory: false, size: 1, modifiedAt: nil, accessedAt: nil, children: [])
        let inner = FileNode(url: URL(fileURLWithPath: "/tmp/inner"), name: "inner", isDirectory: true, size: 0, modifiedAt: nil, accessedAt: nil, children: [leaf, leaf])
        let outer = FileNode(url: URL(fileURLWithPath: "/tmp"), name: "tmp", isDirectory: true, size: 0, modifiedAt: nil, accessedAt: nil, children: [inner, leaf])
        XCTAssertEqual(outer.fileCount, 3)
    }
}
