# Loft — Cleaner Design (V0)

> **HISTORICAL — superseded later the same day.** The 4-category cleanup framing here was replaced by the Storage Explainer (13 categories matching macOS Settings → Storage). For current architecture see [`docs/ARCHITECTURE.md`](../../ARCHITECTURE.md) and [`docs/CHANGELOG.md`](../../CHANGELOG.md).

**Status:** Draft, supersedes the M1 "scan-only" plan (`docs/superpowers/plans/2026-05-01-m1-project-setup-and-basic-scan.md`).

**Date:** 2026-05-31

## Why we're rewriting M1

The original M1 framed Loft as "scan a folder + dump a tree to stdout." That's a wrong shape for the product. Loft's real loop is:

> **find unnecessary files → user reviews and selects → safely delete them.**

A tree dump is not useful on its own — users don't decide what to delete by reading a recursive listing. They decide by category ("system caches? sure, delete those"), and they want the delete to be **safe** (trash, not permanent) and **logged** (so they can trace anything they regret).

This spec defines V0 as a working cleaner with 4 cleanup categories, a categorized dashboard, per-item review, and a trash-first delete flow.

---

## V0 scope

**In:**
- 4 cleanup categories: System Caches, Xcode DerivedData, Old Downloads, Node Modules
- Dashboard showing each category as a card (size + item count + "Review")
- Per-category detail view with item list + checkboxes
- "Move N items (X GB) to Trash" action with confirmation
- Operation log at `~/Library/Logs/Loft/operations.log`
- FDA permission requested **only when needed**, not as a launch gate

**Out (deferred):**
- Duplicate detection (needs hash index — own subproject)
- Treemap visualization (only adds value once we have lots of "uncategorized large files")
- Whole-disk scan (`/`, external volumes) — depends on FDA UX shakedown
- Custom user-defined cleanup rules
- Permanent delete (V1 is trash-only)
- Empty Trash action (different paradigm — needs its own UX)

**Open questions flagged for review (decided autonomously, but worth revisiting):**

1. **Node Modules scan roots.** V0 scans `~/Desktop`, `~/Documents`, `~/Projects` (if they exist) for `node_modules/` dirs. Whether to add `~` itself or let the user configure is TBD — `~` is too broad (would hit `~/Library/...`), but `~/Projects` is a daangn-style convention that may not apply to all users. Currently hard-coded; user can revisit.
2. **"Old" threshold for Downloads.** Currently 30 days since last access (`contentAccessDate`). Could be 60/90/never.
3. **Cache subdirectories shown individually vs. grouped.** V0 groups all of `~/Library/Caches/*` into one category card, with subdirectories listed inside the detail view. Alternative: each app cache as its own card on the dashboard. Current choice keeps the dashboard short.
4. **Confirm threshold.** Currently we show a confirm dialog only when >100 MB or >50 items selected. Smaller deletes go through with one click.

---

## Architecture

Three layers, same as before but reshaped around categories:

- **Models** — pure data
- **Services** — file system + side effects (scanning, trash, logging)
- **Detectors** — one per cleanup category; each owns its detection logic
- **ViewModels** — `@MainActor` glue
- **Views** — SwiftUI screens

```
Loft/
├── Models/
│   ├── FileNode.swift              (existing — reused)
│   ├── ScanProgress.swift           (existing — reused)
│   ├── CleanupCategory.swift        (NEW)
│   ├── CleanupItem.swift            (NEW)
│   └── CategoryReport.swift         (NEW)
├── Services/
│   ├── PermissionChecker.swift      (existing — reworked: no longer a gate)
│   ├── DiskScanner.swift            (existing — reused by detectors)
│   ├── ScanLogger.swift             (existing — reused)
│   ├── CleanupAnalyzer.swift        (NEW — orchestrates all detectors)
│   ├── TrashService.swift           (NEW — NSWorkspace.recycle wrapper)
│   └── OperationLogger.swift        (NEW — append to ~/Library/Logs/Loft/)
├── Detectors/
│   ├── CleanupDetector.swift        (NEW — protocol)
│   ├── CacheDetector.swift          (NEW)
│   ├── DerivedDataDetector.swift    (NEW)
│   ├── OldDownloadsDetector.swift   (NEW)
│   └── NodeModulesDetector.swift    (NEW)
├── ViewModels/
│   └── CleanupViewModel.swift       (replaces ScanViewModel)
└── Views/
    ├── ContentView.swift            (rework — straight to dashboard)
    ├── DashboardView.swift          (NEW — category cards)
    ├── CategoryDetailView.swift     (NEW — item list w/ checkboxes)
    ├── ConfirmDeleteSheet.swift     (NEW)
    └── PermissionBanner.swift       (NEW — dismissible FDA suggestion)
```

**Discarded from M1:** `ScanView.swift`, `ScanViewModel.swift`, `PermissionGateView.swift`. They were correct for "scan a folder and show progress" but wrong for "categorized cleanup." Keeping them around would be confusing; they're removed.

---

## Data model

### `CleanupCategory`

```swift
enum CleanupCategory: String, CaseIterable, Identifiable {
    case systemCaches
    case xcodeDerivedData
    case oldDownloads
    case nodeModules

    var displayName: String { ... }
    var iconSystemName: String { ... }
    var description: String { ... }  // one-liner shown on dashboard card
    var safetyNote: String { ... }   // e.g. "Apps will regenerate these as needed."
}
```

### `CleanupItem`

A single deletable thing — a file or directory.

```swift
struct CleanupItem: Identifiable, Hashable {
    let id: URL
    let url: URL
    let displayName: String      // pretty name shown in list
    let size: Int64              // bytes (uses totalFileAllocatedSize, recursive for dirs)
    let category: CleanupCategory
    let lastAccessed: Date?      // for "old" determination + display
    let subtitle: String?        // optional context, e.g. "from com.apple.Safari"
}
```

### `CategoryReport`

What a Detector produces.

```swift
struct CategoryReport: Identifiable {
    var id: CleanupCategory { category }
    let category: CleanupCategory
    let items: [CleanupItem]
    let totalSize: Int64           // sum of items.size
    let permissionDenied: Bool     // true if scan was blocked by missing permissions
    let scanError: String?         // non-permission errors (display in detail view)
}
```

---

## Detectors

Each detector implements:

```swift
protocol CleanupDetector: Sendable {
    var category: CleanupCategory { get }
    func scan() async -> CategoryReport
}
```

**Detectors never throw** — they catch internally and report via `permissionDenied` / `scanError`. We don't want one failing category to take down the whole dashboard.

### `CacheDetector`

- **Path:** `~/Library/Caches/`
- **Method:** List immediate subdirectories. Each subdirectory becomes one `CleanupItem` (one per app), with:
  - `displayName`: derived from the bundle ID (e.g. `com.apple.Safari` → "Safari")
  - `subtitle`: the raw bundle ID
  - `size`: recursive `totalFileAllocatedSize` of the subdirectory (uses `DiskScanner` internally, then takes `root.totalSize`)
- **Filter:** Skip items < 1 MB to keep the list digestible.

### `DerivedDataDetector`

- **Path:** `~/Library/Developer/Xcode/DerivedData/`
- **Method:** Each subdirectory is a per-project DerivedData folder (e.g. `Loft-avcmyqdmiojekbfsdaffojuxwuxf`). One item per subdirectory.
  - `displayName`: project name extracted from folder (strip the suffix hash)
  - `subtitle`: folder name + last-modified date
- **Filter:** Skip if path doesn't exist (no Xcode user).

### `OldDownloadsDetector`

- **Path:** `~/Downloads/`
- **Method:** List immediate children (files + dirs, **not** recursive — we want top-level Downloads items).
- **Filter:** Include only items where `contentAccessDate` is older than 30 days (and present). Items without access date are skipped (conservative).
- **Per-item size:** `totalFileAllocatedSize` for files, recursive size for directories.
- **Subtitle:** "Last accessed YYYY-MM-DD"

### `NodeModulesDetector`

- **Scan roots:** `~/Desktop`, `~/Documents`, `~/Projects` — only those that exist.
- **Method:** Walk each root recursively (using `DiskScanner` or a focused walker) and collect every directory **named exactly `node_modules`**. Don't recurse into `node_modules` itself.
- **Per-item size:** Recursive `totalFileAllocatedSize`.
- **Subtitle:** Parent project name (e.g. `frontend/node_modules` → "frontend"). Includes "Last modified YYYY-MM-DD".
- **Note:** This is the only detector that may take measurable time on large project folders. Should yield progress via the existing `ScanProgress` stream.

---

## Services

### `CleanupAnalyzer`

Orchestrates all detectors. Runs them concurrently via `withTaskGroup`. Streams `CategoryReport`s as they complete via `AsyncStream` so the dashboard can update incrementally (faster categories appear first).

```swift
actor CleanupAnalyzer {
    func analyze(progress: AsyncStream<CategoryReport>.Continuation?) async {
        let detectors: [any CleanupDetector] = [
            CacheDetector(),
            DerivedDataDetector(),
            OldDownloadsDetector(),
            NodeModulesDetector()
        ]
        await withTaskGroup(of: CategoryReport.self) { group in
            for detector in detectors {
                group.addTask { await detector.scan() }
            }
            for await report in group {
                progress?.yield(report)
            }
            progress?.finish()
        }
    }
}
```

### `TrashService`

Wraps `NSWorkspace.shared.recycle(_:completionHandler:)`. Async wrapper:

```swift
actor TrashService {
    enum TrashError: Error {
        case failed(URL, underlying: Error)
    }

    struct Outcome {
        let succeeded: [URL]
        let failed: [(URL, Error)]
        var totalBytesFreed: Int64  // sum of sizes for succeeded items (caller provides sizes)
    }

    func moveToTrash(_ items: [CleanupItem]) async -> Outcome { ... }
}
```

`NSWorkspace.recycle` returns the new trashed URLs in a completion handler — we wrap that as an async call. Per-item: success → record URL + size; failure → record error.

### `OperationLogger`

Appends one line per operation to `~/Library/Logs/Loft/operations.log` (creating the directory + file as needed). Format:

```
2026-05-31T18:42:11Z trash category=systemCaches succeeded=3 failed=0 bytes=423614976
  + /Users/alden/Library/Caches/com.apple.Safari (412 MB)
  + /Users/alden/Library/Caches/com.spotify.client (8.4 MB)
  + /Users/alden/Library/Caches/com.docker.docker (3.2 MB)
```

Line 1 is a machine-readable header. Subsequent indented lines are human-readable item details. Failed items get a `-` prefix and the error.

### `PermissionChecker` (reworked)

- `hasFullDiskAccess()` — same probe as before (Safari Bookmarks read).
- `openSystemSettings()` — same.
- **Removed:** the launch-gate semantics. We no longer block app launch on FDA. Detectors fail soft when they hit a denied path, and the dashboard surfaces this via the banner.

---

## ViewModel

### `CleanupViewModel`

```swift
@MainActor
final class CleanupViewModel: ObservableObject {
    enum State {
        case idle
        case scanning                              // any category still running
        case loaded                                // all categories done
        case deleting(progress: Int, total: Int)   // delete in flight
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var reports: [CleanupCategory: CategoryReport] = [:]
    @Published private(set) var anyPermissionDenied: Bool = false
    @Published var permissionBannerDismissed: Bool = false

    private let analyzer = CleanupAnalyzer()
    private let trash = TrashService()
    private var scanTask: Task<Void, Never>?

    func startScan() { ... }                       // called on app launch
    func rescan() { ... }                          // called after delete or manual refresh
    func delete(_ items: [CleanupItem]) async { ... }  // calls trash, logs, refreshes affected category
}
```

---

## Views

### `ContentView`

```swift
struct ContentView: View {
    @StateObject private var vm = CleanupViewModel()
    var body: some View {
        DashboardView(vm: vm).onAppear { vm.startScan() }
    }
}
```

No FDA gate. The banner inside `DashboardView` handles permission UX.

### `DashboardView`

- Top: total cleanable size summary ("4.2 GB across 4 categories")
- Optional permission banner (only if `vm.anyPermissionDenied && !permissionBannerDismissed`)
- Grid (2-column) of `CategoryCard` views, one per category
- Each card shows: icon, title, size (or "—" while scanning), item count, "Review →" button (disabled if 0 items or still scanning)
- Loading state: skeleton cards while `state == .scanning`

### `CategoryDetailView`

- Header: category name, safety note, total selected size
- List of `CleanupItem` rows with leading checkbox
  - Default selection: **all checked** for systemCaches and xcodeDerivedData (zero-risk); **none checked** for oldDownloads and nodeModules (user must opt in)
- Each row: name, subtitle, size (right-aligned, monospaced)
- Footer: "Move N items (X GB) to Trash" button (primary) + "Cancel" (back nav)
- Click button → `ConfirmDeleteSheet` if threshold met (>100 MB or >50 items), else direct execute

### `ConfirmDeleteSheet`

- "Move N items to Trash?"
- Total size, sample paths (top 5 by size, then "and N more")
- Buttons: Cancel · Move to Trash (destructive style)

### `PermissionBanner`

- Inline at top of `DashboardView`
- "Loft can find more cleanable files if you enable Full Disk Access."
- Buttons: "Open Settings" · "Dismiss"

---

## Data flow

```
App launches
  ↓
ContentView appears → vm.startScan()
  ↓
CleanupAnalyzer spawns 4 detectors in parallel TaskGroup
  ↓
Each detector reports a CategoryReport when done; vm receives via AsyncStream
  ↓
DashboardView shows cards as reports arrive (skeleton → real)
  ↓
User clicks a card → CategoryDetailView (NavigationStack push)
  ↓
User toggles checkboxes → footer button updates
  ↓
User taps "Move N items to Trash"
  ↓
If above threshold → ConfirmDeleteSheet; else direct
  ↓
vm.delete(items) → TrashService.moveToTrash → OperationLogger.log
  ↓
vm refreshes the affected category report → dashboard updates
```

---

## Error handling

- **Permission denied** during a detector scan: caught inside the detector, `permissionDenied = true` on the report, dashboard banner appears.
- **Permission denied** during trash operation: NSWorkspace's completion handler reports per-item failure. The Outcome surfaces them in a non-blocking alert ("Some items couldn't be moved to Trash"), with the rest logged as succeeded.
- **Disk full** or other I/O errors during trash: same path — surface via Outcome.failed.
- **Detector crashes** (shouldn't happen since they catch internally): TaskGroup is `of: CategoryReport.self`, so a throwing detector would terminate the group. We make detectors non-throwing at the protocol level to prevent this.

---

## Testing strategy

Each unit gets a focused test suite. No mocks beyond temp directories.

**Models:**
- `CleanupItem`, `CategoryReport` — derived properties (totals, identifiability).

**Detectors (each):**
- Happy path: create a known structure in a temp dir, point the detector at it (via dependency-injected root for testability), assert the resulting `CategoryReport`.
- Empty: empty source directory → empty report, no error.
- Filter behavior: e.g., `OldDownloadsDetector` should skip recently-accessed files.

**Services:**
- `TrashService`: create a temp file, call `moveToTrash`, assert source no longer exists. (Real Trash side effect — test cleans up its own trash entries after.)
- `OperationLogger`: write to a temp log path, assert format.
- `CleanupAnalyzer`: stub a couple of detectors to return canned reports, assert aggregation + ordering.

**ViewModel:**
- State transitions (idle → scanning → loaded).
- `delete()` triggers rescan of the affected category and updates the report.

UI: SwiftUI previews only — no UI tests for V0.

---

## Migration from current M1 code

**Keep as-is:**
- `Loft/Models/FileNode.swift`
- `Loft/Models/ScanProgress.swift`
- `Loft/Services/DiskScanner.swift`
- `Loft/Services/ScanLogger.swift`

**Modify:**
- `Loft/Services/PermissionChecker.swift` — keep helpers, drop gate semantics (no code change required, just no longer called from `ContentView`).
- `Loft/ContentView.swift` — replace with the new minimal one above.
- `Loft/LoftApp.swift` — keep (no change needed).

**Delete:**
- `Loft/Views/ScanView.swift`
- `Loft/Views/PermissionGateView.swift`
- `Loft/ViewModels/ScanViewModel.swift`
- `LoftTests/PermissionCheckerTests.swift` — keep, the URL test is still valid.

**Add:** Everything under `Models/Cleanup*`, `Services/{CleanupAnalyzer, TrashService, OperationLogger}`, `Detectors/`, `ViewModels/CleanupViewModel`, `Views/{Dashboard, CategoryDetail, ConfirmDeleteSheet, PermissionBanner}`.

---

## Acceptance criteria for V0

1. App launches → dashboard appears within ~1s with skeleton cards.
2. All 4 detectors run in parallel; each card fills in as its detector finishes.
3. Card sizes match a manual `du -sh` of the underlying paths within ~5%.
4. Clicking a card opens the detail view with the correct items.
5. Selecting items + "Move to Trash" actually moves them to the macOS Trash (verifiable in Finder Trash).
6. `~/Library/Logs/Loft/operations.log` contains one entry per delete operation in the format above.
7. Trash operation is reversible by the user (drag from Trash back to original location).
8. Detectors that hit FDA-restricted paths fail soft + trigger the permission banner.
9. Unit tests pass: `xcodebuild test` on the `Loft` scheme.
10. No mention of the old M1 ScanView in the running app.
