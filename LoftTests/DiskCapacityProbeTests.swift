import XCTest
@testable import Loft

final class DiskCapacityProbeTests: XCTestCase {
    func test_probeRootVolume_returnsPositiveTotal() {
        guard let cap = DiskCapacityProbe.probeRootVolume() else {
            XCTFail("Expected capacity on /")
            return
        }
        XCTAssertGreaterThan(cap.totalBytes, 0)
        XCTAssertGreaterThanOrEqual(cap.usedBytes, 0)
        XCTAssertLessThanOrEqual(cap.usedBytes, cap.totalBytes)
        XCTAssertGreaterThanOrEqual(cap.usedFraction, 0)
        XCTAssertLessThanOrEqual(cap.usedFraction, 1)
    }
}
