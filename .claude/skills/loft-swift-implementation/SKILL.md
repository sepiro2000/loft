---
name: loft-swift-implementation
description: How to write Swift/SwiftUI for Loft — module anatomy, actor-wrapped I/O, errors-as-data, @MainActor view models, Theme.swift design tokens, Trash-first safety, xcodegen, and tests under LoftTests. Use when implementing or editing any Loft Swift code.
---

# Loft Swift Implementation

Build Loft code that reads like the code already there. Match the surrounding idiom, naming, and comment density.

## Read first

The design spec (`_workspace/01_architect_*_spec.md` if present), then `docs/ARCHITECTURE.md` and `docs/MODULES.md`. They define the conventions below in full; this skill is the working summary.

## Conventions (the load-bearing ones)

- **Module layout.** New module → `Loft/Modules/<Name>/{Models,Services,ViewModels,Views}`. Wire it in `AppShell`: enum case + sidebar `ModuleIcon` + `content` branch + a `@StateObject` VM. Editing Storage? It lives at the top of `Loft/` for now — match that.
- **Concurrency.**
  - I/O lives in an `actor` (see `StorageAnalyzer`, `TrashService`, `OperationLogger`).
  - Services are `Sendable`.
  - View models are `@MainActor final class ... : ObservableObject` with `@Published` state.
  - Stream incremental results with `AsyncStream`; fan out parallel work with `TaskGroup`. Honor cancellation.
- **Errors as data, never thrown into the UI.** A scanner/service catches its own I/O and permission failures and folds them into its result type (e.g. `StorageReport.permissionDenied` / `scanError`). One bad subsystem must not poison the dashboard.
- **Design tokens only.** Color/gradient/shadow/typography come from `Design/Theme.swift`. Use `Theme.gradient(for:)`, `cardChrome(...)`, the accent ladder, etc. Adding a visual? Extend the token set — don't inline hex in a view.
- **Safety by default.** Destructive action → route through a Trash-first service (`NSWorkspace.recycle` pattern), gate behind a confirmation when it crosses the size/count threshold, and append to `OperationLogger`. Ambiguous data → read-only (`allowsDirectCleanup` / `isReadOnly` pattern). **Never enumerate `/System`** (firmlink hang).

## TDD

Invoke `superpowers:test-driven-development`. Write the failing test under `LoftTests/<Module>/` first, then implement. Existing tests (`StorageReportTests`, `DiskCapacityProbeTests`, etc.) show the style — pure model/service tests, no UI. Use `LoftTests/Helpers/` for shared fixtures.

## Build loop

```bash
xcodegen generate                                                   # after adding/removing files
xcodebuild -scheme Loft -destination 'platform=macOS' build         # compile
xcodebuild -scheme Loft -destination 'platform=macOS' test          # run LoftTests
```

xcodegen reads `project.yml` and picks up new files under recursive source paths automatically — so **regenerate after any file add/remove** or the build won't see them. Keep the build green at every handoff.

## Output

Source under `Loft/`, tests under `LoftTests/`. A build note to `_workspace/02_implementer_<slug>_notes.md`: files changed, test status, anything the spec didn't cover. Hand to QA only on a green build.
