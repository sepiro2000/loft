# Loft Changelog

A rough, narrative log of how Loft evolved. Dates are when work landed, not when the conversation about it started.

## 2026-06-14 — Ask AI

- `PromptBuilder` generates markdown prompts for items, categories, and directories — full context: name, path, size, last-modified, category, cleanup hint.
- `LLMRouter` copies to clipboard or opens `https://chatgpt.com/?q=...` / `https://claude.ai/new?q=...` with URL-encoded prompts.
- `AskAIMenu` view — `.pill` style in detail headers, `.icon` style next to each item row. Menu options: Copy / Open in ChatGPT / Open in Claude. Briefly shows "Copied!" feedback in-menu.

## 2026-06-07 — Recursive drill-down

- New `DirectoryBrowserView` async-loads any directory's immediate children via `ScannerHelpers.scanDirectChildren`. Lazy by design — only the folder you're looking at gets walked.
- `DirectoryDestination` value pushed onto the NavigationStack from `ItemRow`'s drill chevron, so every directory in every category drills recursively.
- `ItemRow` extracted from `CategoryDetailView` into its own file. Inline expand/collapse logic dropped (was only used by SystemDataScanner's pre-populated children); the unified pattern is push navigation.
- `SystemDataScanner` no longer pre-populates `children` — users drill in via the chevron.

## 2026-06-06 — Window resize + read-only awareness

- `LoftApp` switched to `.windowResizability(.contentMinSize)`; default size bumped to 1140×780. Window is now freely resizable.
- `StorageCategory.allowsDirectCleanup` introduced. Applications / Photos / Mail / iCloud / Trash / Time Machine / Other are read-only — no checkboxes, no Move-to-Trash bar, instead a `revealHint` callout per category and a more prominent per-row Reveal pill.
- `StorageCategory.revealHint` strings explain the right tool ("Use Mail.app to delete messages", "Empty Trash via Finder", etc.).
- Bottom scroll behavior fixed: `itemList.safeAreaInset(edge: .bottom)` for the action bar, scroll indicators set to `.automatic`, increased bottom padding.
- Signing finalised: Apple Development cert (Team `CFYT3V5Z38`) generated, WWDR G3 intermediate installed, `project.yml` updated. Permissions now persist across rebuilds. Test target signed with the same team to match the host app.

## 2026-06 — Onboarding + Other as a real category

- `OnboardingView` — single FDA explainer on first launch. Auto-polls `PermissionChecker.hasFullDiskAccess()` every 1.5s and on `NSApplication.didBecomeActiveNotification`; transitions to the dashboard the moment FDA is granted. "Skip for now" sets `@AppStorage("onboardingDismissed")`.
- `.other` promoted from a synthesized bar segment to a first-class `StorageCategory`. The VM computes its size after every scan / rescan via `synthesizeOtherReport()`. The detail view replaces the empty state with a "Likely Contributors" list pulled from `category.likelyContributors`.
- Capacity bar tooltip rewritten to be cursor-anchored (`.onContinuousHover` + `.overlay`) — appears as a white card next to the cursor with category name, size, percentage, and an optional explainer.
- Per-category gradient palette widened — categories now branch into distinct hues (blue Applications, amber Documents, rose Photos, violet Media, etc.) while brand greens anchor the primary CTAs.

## 2026-05-31 — Reduce the "Other" mystery

- `SystemDataScanner` extended to include `/Library/Application Support`, `/Library/Logs`, `/Library/Extensions`, `/private/var/db`, `/private/var/log`.
- `DeveloperScanner` extended to include `/opt/homebrew`, `/usr/local/Homebrew`, `/usr/local/Cellar`, `.pnpm-store`, `.rustup`, CocoaPods download cache.
- `MacOSSystemScanner` attempted (`/System`) — caused a non-terminating walk via firmlinks into `/System/Volumes/Data` and put the process into uninterruptible D-state. **Removed.** The remaining unaccounted bytes live in `.other` with an explainer noting that macOS's sealed system files are unmeasurable from userland.

## 2026-05-31 — Storage Explainer pivot

- The dashboard was rebuilt around "what's on your disk", not "what to clean":
  - `DiskCapacityProbe` reads `volumeAvailableCapacityForImportantUsageKey` to match macOS Settings's number.
  - `CapacityBar` shows a segmented horizontal bar with each category as its own segment.
  - 12 categories matching macOS Settings → Storage: Applications, Developer, Documents, Downloads, Desktop, Photos, Music & Movies, Mail, iCloud Drive, Trash, Time Machine, System Data.
- The earlier 4-category "Cleanup" model (`CleanupCategory`, `CleanupItem`, `CleanupDetector`, four detectors, `CleanupAnalyzer`, `CleanupViewModel`) was deleted in favour of the broader `Storage*` types. Cleanup hints are now metadata on items, not a separate concept.
- Sort picker (Size / Name) added to the dashboard grid.

## 2026-05-31 — Verdant Loft repaint

- Theme rewritten from "Sunset Loft" (warm dark amber/coral) to "Verdant Loft" (bright cream + green-family gradients).
- `.preferredColorScheme(.light)` set explicitly across the app.
- Card chrome simplified for the light theme — solid white-ish surface + thin green border + soft green-tinted drop shadow (no glassmorphism in the light palette).
- Background uses cream + two radial green glows; the grain texture used in the dark theme was dropped because it reads as noise on light backgrounds.

## 2026-05-31 — Sunset Loft design system

- Initial design system in `Theme.swift` + `WarmBackground.swift`: warm dark palette, amber/coral gradients, glassmorphism cards.
- `AppShell` shell introduced — narrow left sidebar with module rail + main content area. Built deliberately module-agnostic so a future second module (e.g. process explorer, network inspector) drops in without rework.

## 2026-05-31 — V0 Cleaner

- Working cleanup module shipped: 4 categories (System Caches, Xcode DerivedData, Old Downloads, Node Modules).
- `CleanupAnalyzer`, four `CleanupDetector` implementations, `TrashService`, `OperationLogger`.
- Dashboard with per-category cards, detail view with checkbox selection, ConfirmDeleteSheet, PermissionBanner.
- Tests for every model, scanner, service. Trash test goes through real macOS Trash.

This was superseded by the Storage Explainer pivot later the same day after a "scan is the means, not the end" reframing.

## 2026-05-01 — M1 scan skeleton

- xcodegen scaffold (`project.yml` driving `Loft.xcodeproj` generation), macOS 14 deployment target, App Sandbox off.
- `FileNode` model, `DiskScanner` actor doing recursive async walks via `FileManager.enumerator`, `ScanProgress`, `ScanLogger` (OSLog wrapper).
- `PermissionChecker` (FDA detection by reading `~/Library/Safari/Bookmarks.plist`).
- `ScanView`, `PermissionGateView`, `ScanViewModel` — all later deleted when the product became something other than a folder-picker tree-dumper.
- 7 tests on the scanner and model.

This was framed as "M1 of a disk visualiser." The user pointed out a few hours later that the value isn't seeing a tree, it's understanding what's on disk and acting on it. That's where the cleaner and then the explainer came from.
