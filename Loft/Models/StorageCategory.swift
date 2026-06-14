import Foundation

/// macOS Settings → Storage style categorisation.
enum StorageCategory: String, CaseIterable, Identifiable, Hashable, Sendable {
    case applications
    case developer
    case documents
    case downloads
    case desktop
    case photos
    case media
    case mail
    case iCloudDrive
    case trash
    case timeMachine
    case systemData
    case other

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .applications:  return "Applications"
        case .developer:     return "Developer"
        case .documents:     return "Documents"
        case .downloads:     return "Downloads"
        case .desktop:       return "Desktop"
        case .photos:        return "Photos"
        case .media:         return "Music & Movies"
        case .mail:          return "Mail"
        case .iCloudDrive:   return "iCloud Drive"
        case .trash:         return "Trash"
        case .timeMachine:   return "Time Machine"
        case .systemData:    return "System Data"
        case .other:         return "Other"
        }
    }

    var iconSystemName: String {
        switch self {
        case .applications:  return "square.grid.2x2.fill"
        case .developer:     return "hammer.fill"
        case .documents:     return "doc.text.fill"
        case .downloads:     return "arrow.down.circle.fill"
        case .desktop:       return "macwindow"
        case .photos:        return "photo.fill.on.rectangle.fill"
        case .media:         return "play.rectangle.fill"
        case .mail:          return "envelope.fill"
        case .iCloudDrive:   return "icloud.fill"
        case .trash:         return "trash.fill"
        case .timeMachine:   return "clock.arrow.circlepath"
        case .systemData:    return "gearshape.2.fill"
        case .other:         return "questionmark.folder.fill"
        }
    }

    var shortDescription: String {
        switch self {
        case .applications:  return "Apps in /Applications and your home folder."
        case .developer:     return "Xcode DerivedData, simulators, node_modules, package caches."
        case .documents:     return "Top-level items in ~/Documents."
        case .downloads:     return "Items in ~/Downloads — anything you grabbed off the web."
        case .desktop:       return "Files sitting on your Desktop."
        case .photos:        return "Your Pictures folder, including Photos Libraries."
        case .media:         return "Music files and movies in your user folders."
        case .mail:          return "Local cache of your Mail.app messages and attachments."
        case .iCloudDrive:   return "Files synced under iCloud Drive."
        case .trash:         return "Items currently in the Trash, waiting to be emptied."
        case .timeMachine:   return "Local Time Machine snapshots macOS keeps on your SSD."
        case .systemData:    return "The catch-all macOS hides: caches, app containers, system temp."
        case .other:         return "Disk space Loft can't directly measure. Tap to see likely contributors."
        }
    }

    var explainNote: String? {
        switch self {
        case .systemData:
            return "macOS calls this “System Data” and doesn’t tell you what’s inside. Loft does."
        case .timeMachine:
            return "macOS keeps recent snapshots on this SSD so you can browse old versions. The OS auto-purges them when space runs low. Loft shows the count + approximate size; deleting is done via Disk Utility or `tmutil`."
        case .applications:
            return "Apps include their data. Big numbers usually mean the app itself is large (Xcode, IDEs, video tools)."
        case .developer:
            return "Most things here regenerate themselves — DerivedData and caches are safe to clean."
        case .photos:
            return "Photo Libraries (.photoslibrary bundles) include all originals, edits, and thumbnails."
        case .iCloudDrive:
            return "Files marked as “Optimize Mac Storage” may not be local — only the locally-cached portion shows here."
        case .other:
            return "This is the difference between your total used disk space and everything Loft was able to categorize. macOS's sealed system files and APFS metadata are the usual suspects — Loft cannot safely walk them."
        default:
            return nil
        }
    }

    /// Read-only categories cannot have items deleted from inside the app.
    var isReadOnly: Bool {
        switch self {
        case .timeMachine, .other: return true
        default: return false
        }
    }

    /// Whether Loft's "Move to Trash" action makes sense for this category.
    /// Apps, Photos, Mail, iCloud are managed by their own apps — Loft only reveals them in Finder.
    var allowsDirectCleanup: Bool {
        switch self {
        case .developer, .documents, .downloads, .desktop, .media, .systemData:
            return true
        case .applications, .photos, .mail, .iCloudDrive, .trash, .timeMachine, .other:
            return false
        }
    }

    /// Short hint shown in the detail header for read-only categories explaining what to do instead.
    var revealHint: String? {
        switch self {
        case .applications:
            return "Loft can't uninstall apps — open the app's location in Finder, then drag to Trash."
        case .photos:
            return "Use the Photos app to delete photos and videos so the library stays consistent."
        case .mail:
            return "Use Mail.app to delete messages — Loft just shows where Mail keeps its on-disk cache."
        case .iCloudDrive:
            return "Manage these in Finder or iCloud Drive — Loft shows only the locally-cached portion."
        case .trash:
            return "Use Finder's “Empty Trash” to clear all items at once."
        default:
            return nil
        }
    }

    /// Likely contributors shown in the Other detail view when items are empty.
    var likelyContributors: [(title: String, detail: String)] {
        guard self == .other else { return [] }
        return [
            (
                title: "macOS sealed system files",
                detail: "/System holds the read-only OS itself — typically 10–15 GB. Loft can't walk it safely (firmlink loops), so it appears here."
            ),
            (
                title: "APFS metadata & filesystem overhead",
                detail: "Block bitmap, snapshot deltas, encryption metadata. Small per item but adds up on a full SSD."
            ),
            (
                title: "Cloud sync containers (CloudStorage)",
                detail: "Google Drive, Dropbox, OneDrive store cached/synced files under ~/Library/CloudStorage."
            ),
            (
                title: "Other users' folders",
                detail: "If this Mac has multiple accounts, /Users/<other> appears here — Loft only scans your home folder."
            ),
            (
                title: "Apps writing outside standard locations",
                detail: "A few apps store data outside ~/Library or /Library. They aren't covered by any specific category."
            )
        ]
    }
}
