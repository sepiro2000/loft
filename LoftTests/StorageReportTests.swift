import XCTest
@testable import Loft

final class StorageReportTests: XCTestCase {
    private func item(size: Int64, category: StorageCategory = .systemData) -> StorageItem {
        StorageItem(
            url: URL(fileURLWithPath: "/tmp/\(UUID().uuidString)"),
            displayName: "x",
            size: size,
            category: category,
            isDirectory: false
        )
    }

    func test_report_holdsExplicitTotalSize() {
        let report = StorageReport(
            category: .systemData,
            topItems: [item(size: 100), item(size: 200)],
            totalSize: 5_000,           // intentionally larger — topItems is truncated, total covers all
            totalItemCount: 42
        )
        XCTAssertEqual(report.totalSize, 5_000)
        XCTAssertEqual(report.totalItemCount, 42)
        XCTAssertEqual(report.topItems.count, 2)
    }

    func test_emptyHelper() {
        let r = StorageReport.empty(.trash)
        XCTAssertEqual(r.totalSize, 0)
        XCTAssertEqual(r.totalItemCount, 0)
        XCTAssertEqual(r.topItems.count, 0)
        XCTAssertFalse(r.permissionDenied)
    }

    func test_emptyHelper_withPermissionDenied() {
        let r = StorageReport.empty(.systemData, permissionDenied: true)
        XCTAssertTrue(r.permissionDenied)
    }
}
