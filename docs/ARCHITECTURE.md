# Loft Architecture

This is a snapshot of how Loft is built today. For the evolution that led here, see [`CHANGELOG.md`](CHANGELOG.md).

## Top-level shape

```
LoftApp
└── ContentView                    routes Onboarding vs AppShell
    ├── OnboardingView             one-shot FDA explainer (polled auto-advance)
    └── AppShell                   sidebar + content area
        ├── Sidebar                module rail (currently just Storage + Coming Soon dots)
        └── NavigationStack
            ├── DashboardView      capacity bar + 13 category cards + sort picker
            ├── CategoryDetailView per-category items
            └── DirectoryBrowserView arbitrary folder, async-loaded
```

`AppShell.Module` is an enum with a single `.storage` case for now. The shell layout is module-agnostic, so adding a second module is "register a new sidebar icon + a new content branch in `AppShell.content`".

## Data flow

1. `StorageViewModel.startScan()` fires on `AppShell` first appear.
2. `DiskCapacityProbe.probeRootVolume()` reads `volumeTotalCapacityKey` + `volumeAvailableCapacityForImportantUsageKey` (matches macOS Settings).
3. `StorageAnalyzer.analyze(progress:)` spawns one task per scanner inside a `TaskGroup`. Each scanner streams a `StorageReport` back through an `AsyncStream`.
4. The VM updates `@Published reports` as each report arrives — the dashboard cards animate in incrementally.
5. After every scanner has reported, the VM calls `synthesizeOtherReport()` which computes `capacity.usedBytes - sum(reports for every other category)` and stores it under `.other`.

Subsequent rescans (`rescanCategory(_:)`) run only that single scanner, then re-synthesize Other.

## Models

| File | Type | Role |
| --- | --- | --- |
| `Models/DiskCapacity.swift` | `struct DiskCapacity` | Total / available / used bytes for the root volume. |
| `Models/StorageCategory.swift` | `enum StorageCategory` | 13 cases. Owns display name, icon, gradients-key, `allowsDirectCleanup`, `isReadOnly`, `explainNote`, `revealHint`, and per-`.other` `likelyContributors`. |
| `Models/StorageItem.swift` | `struct StorageItem` | One row in any list — file or directory. Carries optional `cleanupHint` (safeToDelete / userReview) and (legacy) `children`. Conforms to `Recyclable` so it can be passed to `TrashService`. |
| `Models/StorageReport.swift` | `struct StorageReport` | What a scanner returns: `topItems` (truncated for display), `totalSize`, `totalItemCount`, `permissionDenied`, `scanError`. |
| `Models/DirectoryDestination.swift` | `struct DirectoryDestination` | `Hashable` value pushed onto `NavigationStack` for folder drill-down. |
| `Models/FileNode.swift` | `struct FileNode` | Legacy tree node from the M1 scanner. Still used by `DiskScanner`. |
| `Models/ScanProgress.swift` | `struct ScanProgress` | Legacy progress DTO. |

## Scanners

Each scanner conforms to `StorageScanner` and **never throws** — permission failures and other I/O errors are folded into `StorageReport.permissionDenied` / `scanError`. This isolation keeps one bad scanner from poisoning the whole dashboard.

| Scanner | Scans | Notes |
| --- | --- | --- |
| `ApplicationsScanner` | `/Applications`, `~/Applications` | Reports each `.app` bundle and any other top-level dir (e.g. `Utilities`). |
| `DeveloperScanner` | Xcode DerivedData, CoreSimulator devices, Homebrew (`/opt/homebrew`, `/usr/local/Homebrew`, `/usr/local/Cellar`), npm/yarn/pnpm/gradle/cargo/cocoapods caches, `node_modules` under `~/Desktop`, `~/Documents`, `~/Projects`, `~/Developer`. | Tags items with `safeToDelete` (caches) or `userReview` (node_modules, simulators). |
| `DocumentsScanner` | `~/Documents` top level | Subtitle includes file kind + last modified. |
| `DownloadsScanner` | `~/Downloads` top level | Files older than 30 days flagged `userReview` and subtitled "Stale". |
| `DesktopScanner` | `~/Desktop` top level | |
| `PhotosScanner` | `~/Pictures` top level | `.photoslibrary` bundles labelled and treated as opaque (size includes everything inside). |
| `MediaScanner` | `~/Music`, `~/Movies` top level | |
| `MailScanner` | `~/Library/Mail` top level | Read-only category. |
| `iCloudDriveScanner` | `~/Library/Mobile Documents/com~apple~CloudDocs` top level | Reflects local cache, not iCloud-only files. |
| `TrashScanner` | `~/.Trash` top level | Read-only — use Finder's Empty Trash. |
| `TimeMachineScanner` | `tmutil listlocalsnapshots /` + APFS purgeable diff | Snapshot count from tmutil; size is `important-available − raw-available` (approximation). |
| `SystemDataScanner` | `~/Library/{Caches,Containers,Group Containers,Application Support,Logs}`, `/Library/{Application Support,Caches,Logs,Extensions}`, `/private/var/{folders,db,log}` | The "demystify System Data" category. |
| (synthesized) | — | `.other` is computed in `StorageViewModel.synthesizeOtherReport()` after all scanners report. Its detail view shows `category.likelyContributors`. |

`Scanners/ScannerHelpers.swift` provides:

- `totalAllocatedSize(of:)` — fast recursive sum via `FileManager.enumerator`, **does not** skip package descendants (so `.app` and `.photoslibrary` contribute real on-disk size).
- `sizeOfEntry(at:)` — file size for files, recursive for directories.
- `scanDirectChildren(of:category:topLimit:...)` — generic "list immediate children, size each, sort by size, truncate" used by most scanners and by `DirectoryBrowserView`.

**`/System` is deliberately never scanned** — firmlinks into `/System/Volumes/Data` create non-terminating loops that put the process into uninterruptible D-state.

## Services

| File | Role |
| --- | --- |
| `Services/DiskCapacityProbe.swift` | Reads volume capacity. Returns `nil` only on truly inaccessible volumes. |
| `Services/StorageAnalyzer.swift` | `actor` that runs all scanners in parallel via `TaskGroup` and streams reports through `AsyncStream<StorageReport>`. |
| `Services/DiskScanner.swift` | Legacy recursive walker — still used by some scanners via helpers; returns full `FileNode` trees. |
| `Services/TrashService.swift` | `actor` wrapping `NSWorkspace.shared.recycle(_:completionHandler:)`. Accepts anything conforming to `Recyclable`. |
| `Services/OperationLogger.swift` | `actor` that appends to `~/Library/Logs/Loft/operations.log`. ISO-8601 timestamp header + per-item details. |
| `Services/PermissionChecker.swift` | FDA probe (`~/Library/Safari/Bookmarks.plist` then `~/Library/Mail`) + System Settings deep link. No longer a launch gate. |
| `Services/PromptBuilder.swift` | Generates LLM prompts for an item, a category, or a directory. Markdown-formatted, includes path, size, last-modified, category context. |
| `Services/LLMRouter.swift` | `copyToClipboard(_:)` and `open(_:prompt:)` for ChatGPT / Claude web URLs. |
| `Services/ScanLogger.swift` | OSLog wrapper. |

## ViewModel

`ViewModels/StorageViewModel.swift` is the single `@MainActor` `ObservableObject` driving the UI. Public surface:

- `@Published var state: State` — `.idle | .scanning | .loaded | .deleting`
- `@Published var capacity: DiskCapacity?`
- `@Published var reports: [StorageCategory: StorageReport]`
- `@Published var anyPermissionDenied`, `permissionBannerDismissed`
- `startScan()`, `rescanCategory(_:)`, `delete(items:)`

`delete(items:)` calls `TrashService`, logs via `OperationLogger`, then triggers a per-category rescan so the dashboard updates.

## Design system

`Design/Theme.swift` owns every color, gradient, shadow, and font helper:

- **Verdant Loft palette** — cream-mint backgrounds, dark green-black text, lime → spring → mint → verdant accent ladder. Brand greens (`lime`, `spring`, `verdant`) anchor the primary surface; per-category gradients fan out into broader hues (blue Applications, amber Documents, rose Photos, etc.) for visual separation while staying in the light palette.
- `gradient(for:)` / `tintColor(for:)` switch by `StorageCategory`.
- `cardChrome(cornerRadius:)` view modifier composes the surface + soft border + green-tinted shadow used by every card.
- `primaryGradient`, `glowGradient`, `secondaryGlow` drive the global background and CTAs.

`Design/WarmBackground.swift` (kept under its old filename for git continuity) renders the cream gradient plus two radial green glows.

## Views

| File | Notes |
| --- | --- |
| `Views/AppShell.swift` | Sidebar + content. NavigationStack registers two destinations: `StorageCategory` → `CategoryDetailView`, `DirectoryDestination` → `DirectoryBrowserView`. |
| `Views/DashboardView.swift` | Hero card (capacity), permission banner, sort picker (Size / Name), 13 category cards in adaptive grid. |
| `Views/CapacityBar.swift` | Segmented capacity bar + cursor-anchored floating tooltip (via `.onContinuousHover` + `.overlay`) + interactive legend. Hovering a legend row highlights the corresponding segment and vice versa. |
| `Views/CategoryDetailView.swift` | Header (icon, summary, callouts, Ask-AI pill) + item list + bottom action bar (`safeAreaInset` so the scroll content respects it). Special `.other` rendering shows `likelyContributors`. |
| `Views/DirectoryBrowserView.swift` | Pushed for arbitrary folders. Async loads via `ScannerHelpers.scanDirectChildren`. Same ItemRow + actionBar pattern. |
| `Views/ItemRow.swift` | Shared row: checkbox (if cleanable), name + subtitle + cleanup-badge, size, Reveal pill, Ask-AI icon, drill chevron (if directory). |
| `Views/AskAIMenu.swift` | Drop-in menu — Copy / Open in ChatGPT / Open in Claude. Two styles: pill (for headers), icon (for rows). |
| `Views/ConfirmDeleteSheet.swift` | Modal shown when delete crosses the size / count threshold. |
| `Views/PermissionBanner.swift` | Dismissible FDA suggestion at the top of the dashboard when any scanner hit a permission error. |
| `Views/OnboardingView.swift` | First-run welcome with FDA steps. Polls `PermissionChecker.hasFullDiskAccess()` every 1.5s and on `didBecomeActiveNotification`; auto-routes to `AppShell` on grant. "Skip for now" sets a `@AppStorage` flag. |

## Safety and permissions

- **No /System walks** — firmlinks make this unsafe (caused an unkillable hang during dev).
- **`StorageCategory.allowsDirectCleanup`** — Applications, Photos, Mail, iCloud, Trash, Time Machine, and Other are read-only inside Loft. They get a `revealHint` callout and per-row Reveal buttons; no checkboxes.
- **`StorageCategory.isReadOnly`** — additionally true for Time Machine and Other (categories where no underlying file deletion is appropriate).
- **Trash-first** — `TrashService` uses `NSWorkspace.recycle` so everything goes through the macOS Trash and stays recoverable.
- **Confirmation threshold** — delete dialog appears when selection exceeds 100 MB or 50 items.
- **Operation log** — `~/Library/Logs/Loft/operations.log` records every delete: ISO-8601 header + per-item paths + sizes + any errors.
- **FDA optional** — the app launches and works without FDA; categories that need it fail soft and surface a banner.

## Navigation

A single `NavigationStack` lives inside `AppShell.content`. Destinations:

```swift
.navigationDestination(for: StorageCategory.self) { cat in
    CategoryDetailView(category: cat, vm: vm)
}
.navigationDestination(for: DirectoryDestination.self) { dest in
    DirectoryBrowserView(directoryURL: dest.url, category: dest.category, vm: vm)
}
```

`ItemRow` pushes `DirectoryDestination(url:category:)` from its drill chevron whenever the item is a real on-disk directory. Drill-down works recursively — clicking into `~/Library/Containers/com.apple.X` walks into that container, and so on.

## Build configuration

- **xcodegen** generates `Loft.xcodeproj` from `project.yml`. Run `xcodegen generate` after adding/removing source files.
- **Signing** — base settings use `CODE_SIGN_STYLE: Automatic`, `CODE_SIGN_IDENTITY: "Apple Development"`, `DEVELOPMENT_TEAM: CFYT3V5Z38`. Applies to both the app and the test bundle so they have matching Team IDs.
- **App Sandbox: OFF** — Loft needs to read arbitrary user directories.
- **Hardened Runtime: ON** — Apple Development cert satisfies this.
- **Window** — `.windowResizability(.contentMinSize)` + `.defaultSize(1140, 780)` + `.windowStyle(.hiddenTitleBar)`. Content sets `.preferredColorScheme(.light)` explicitly because the palette is a light theme.

## What's not (yet) here

- Multi-window support.
- Localization (English-only display strings).
- Notarized distributed build.
- Per-category re-ordering or hiding by the user.
- An installed-LLM bridge (the AI links open the web client; no app-to-app messaging yet).
- Module #2 (Loft is designed as an all-in-one toolbox but currently ships only Storage).
