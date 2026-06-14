import XCTest
@testable import Loft

final class StorageCategoryTests: XCTestCase {
    func test_allCases_haveDistinctDisplayNames() {
        let names = StorageCategory.allCases.map(\.displayName)
        XCTAssertEqual(Set(names).count, names.count)
    }

    func test_allCases_haveNonEmptyMetadata() {
        for category in StorageCategory.allCases {
            XCTAssertFalse(category.displayName.isEmpty)
            XCTAssertFalse(category.iconSystemName.isEmpty)
            XCTAssertFalse(category.shortDescription.isEmpty)
        }
    }

    func test_systemData_hasExplainNote() {
        XCTAssertNotNil(StorageCategory.systemData.explainNote)
    }

    func test_id_matchesRawValue() {
        XCTAssertEqual(StorageCategory.systemData.id, "systemData")
    }
}
