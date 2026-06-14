import Foundation

/// Per-category scan result.
struct StorageReport: Identifiable, Sendable {
    var id: StorageCategory { category }
    let category: StorageCategory

    /// Top items by size (truncated for display).
    let topItems: [StorageItem]

    /// Sum across ALL items in the category, not just the truncated topItems.
    let totalSize: Int64

    /// Total count across ALL items.
    let totalItemCount: Int

    let permissionDenied: Bool
    let scanError: String?

    init(
        category: StorageCategory,
        topItems: [StorageItem],
        totalSize: Int64,
        totalItemCount: Int,
        permissionDenied: Bool = false,
        scanError: String? = nil
    ) {
        self.category = category
        self.topItems = topItems
        self.totalSize = totalSize
        self.totalItemCount = totalItemCount
        self.permissionDenied = permissionDenied
        self.scanError = scanError
    }

    static func empty(_ category: StorageCategory, permissionDenied: Bool = false, scanError: String? = nil) -> StorageReport {
        StorageReport(
            category: category,
            topItems: [],
            totalSize: 0,
            totalItemCount: 0,
            permissionDenied: permissionDenied,
            scanError: scanError
        )
    }
}
