import Foundation

/// Navigation value used to push a `DirectoryBrowserView` for drilling into a folder.
/// Carries the category for theming continuity.
struct DirectoryDestination: Hashable, Sendable {
    let url: URL
    let category: StorageCategory
}
