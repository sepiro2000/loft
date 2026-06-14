import Foundation

/// One thing on disk that Loft wants to show — a file, a directory, or an aggregated source.
struct StorageItem: Identifiable, Hashable, Sendable {
    let id: URL
    let url: URL
    let displayName: String
    let size: Int64
    let category: StorageCategory
    let isDirectory: Bool
    let lastModified: Date?
    let lastAccessed: Date?
    let subtitle: String?

    /// If non-nil, this item is itself a container of further items
    /// the user can review (e.g. "~/Library/Caches" expands to per-app caches).
    let children: [StorageItem]?

    /// Optional badge: surfaces "safe to clean" hints in the UI.
    let cleanupHint: CleanupHint?

    init(
        url: URL,
        displayName: String,
        size: Int64,
        category: StorageCategory,
        isDirectory: Bool,
        lastModified: Date? = nil,
        lastAccessed: Date? = nil,
        subtitle: String? = nil,
        children: [StorageItem]? = nil,
        cleanupHint: CleanupHint? = nil
    ) {
        self.id = url
        self.url = url
        self.displayName = displayName
        self.size = size
        self.category = category
        self.isDirectory = isDirectory
        self.lastModified = lastModified
        self.lastAccessed = lastAccessed
        self.subtitle = subtitle
        self.children = children
        self.cleanupHint = cleanupHint
    }
}

enum CleanupHint: String, Sendable {
    case safeToDelete    // caches, DerivedData — apps regenerate
    case userReview      // node_modules, old downloads — needs the user's call
}

extension CleanupHint {
    var label: String {
        switch self {
        case .safeToDelete: return "Safe to clean"
        case .userReview:   return "Review before clean"
        }
    }
}
