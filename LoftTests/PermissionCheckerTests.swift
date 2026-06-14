import XCTest
@testable import Loft

final class PermissionCheckerTests: XCTestCase {
    func test_systemSettingsURL_pointsToFullDiskAccessPane() {
        let url = PermissionChecker.systemSettingsURL
        XCTAssertEqual(url.absoluteString, "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")
    }
}
