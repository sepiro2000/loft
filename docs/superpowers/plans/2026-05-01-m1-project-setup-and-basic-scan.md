# M1: Project Setup + Basic Scan Implementation Plan

> **HISTORICAL — fully superseded.** The "scan a folder, dump a tree" framing here was the first prototype; the product rebuilt around Storage Explainer + safe-delete + Ask AI on the same code base. The `ScanView`, `PermissionGateView`, and `ScanViewModel` listed here no longer exist. Kept for narrative/trace value. For current state see [`docs/ARCHITECTURE.md`](../../ARCHITECTURE.md).

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Bootstrap Loft as a macOS SwiftUI app with a Full Disk Access permission flow and a working single-directory recursive scan that prints results to the Xcode console.

**Architecture:** SwiftUI App (MVVM-lite). Three layers: `Models/` (pure data), `Services/` (scan + permission + log, all async via Swift Concurrency), `Views/` (SwiftUI screens). The first run shows a permission gate that drives the user to System Settings; once granted, a "Pick Folder" view triggers a `DiskScanner` that streams progress via `AsyncStream` and dumps the final tree to stdout. No visualization yet — that arrives in M2.

**Tech Stack:** Swift 5.9+, SwiftUI, AppKit (`NSWorkspace`, `NSOpenPanel`), Foundation (`FileManager`, `URLResourceValues`), `OSLog`, Swift Concurrency. macOS 14+ deployment target. App Sandbox **disabled** for FDA. No third-party dependencies.

---

## Open Decisions (confirm before execution)

These choices were made by the planner; flag if you want any reversed before code is written:

1. **App Sandbox: OFF.** FDA + sandbox is awkward (sandbox forces user-selected files only, defeating the point). The spec says "초기에는 직접 빌드 (개인 사용)", so we start unsandboxed. Re-enable later if/when targeting App Store.
2. **Xcode project, created by hand by the user** (we ship a step-by-step recipe in Task 1). Generating `.xcodeproj/project.pbxproj` by writing raw plist is fragile and would break in subtle ways with Xcode upgrades. The user opens Xcode once for ~2 minutes; from then on we touch only Swift sources.
3. **Hardened Runtime: ON, Library Validation: ON.** macOS Sonoma defaults; needed for Notarization later.
4. **FDA detection heuristic:** attempt to read `~/Library/Safari/Bookmarks.plist`. If it throws `NSCocoaErrorDomain` 257 (no permission) or returns EPERM, FDA is not granted. (`Mail` envelope or `~/Library/Application Support/com.apple.TCC/TCC.db` are alternatives but Safari is the most stable.)
5. **Scan target:** user-picked folder via `NSOpenPanel`. Whole-disk scan (and `/`/external volumes) come in M3.
6. **Concurrency:** one root `Task`, parallel directory walks via `TaskGroup`, progress reported through an `AsyncStream<ScanProgress>`. No `OperationQueue`, no Combine.
7. **Logging:** `OSLog` (subsystem `com.daangn.alden.Loft`) for debug; M1 does **not** yet write `~/Library/Logs/Loft/operations.log` — that lands when destructive ops appear in M3.

If any of these are wrong, say so and we revise before Task 1.

---

## File Structure

```
Loft/                                       # repo root (= /Users/alden/Desktop/Project/loft)
├── .gitignore
├── docs/superpowers/plans/                 # (this plan lives here)
├── Loft.xcodeproj/                         # created via Xcode GUI in Task 1
├── Loft/
│   ├── LoftApp.swift                       # @main, WindowGroup
│   ├── Loft.entitlements                   # sandbox=off, hardened runtime
│   ├── Info.plist                          # NSDesktopFolderUsageDescription etc.
│   ├── Models/
│   │   ├── FileNode.swift                  # recursive tree node (struct, Identifiable)
│   │   └── ScanProgress.swift              # progress event (files seen, current path, bytes)
│   ├── Services/
│   │   ├── PermissionChecker.swift         # FDA probe + System Settings deep-link
│   │   ├── DiskScanner.swift               # async recursive walker
│   │   └── ScanLogger.swift                # OSLog wrapper
│   ├── ViewModels/
│   │   └── ScanViewModel.swift             # @MainActor ObservableObject
│   └── Views/
│       ├── ContentView.swift               # routes between PermissionGate and Scan
│       ├── PermissionGateView.swift        # FDA-not-granted state + "Open Settings"
│       └── ScanView.swift                  # "Pick Folder" + progress + done
└── LoftTests/
    ├── FileNodeTests.swift
    ├── DiskScannerTests.swift              # uses tmp dirs, no real FS dependence
    └── PermissionCheckerTests.swift        # only the deep-link URL builder
```

**Why this split:** each Service is independently testable without UI; ViewModels are the only `@MainActor` glue; Views stay declarative.

---

## macOS APIs Used

| Need | API | Notes |
| --- | --- | --- |
| Recursive walk | `FileManager.enumerator(at:includingPropertiesForKeys:options:errorHandler:)` | `[.skipsHiddenFiles, .skipsPackageDescendants]` for M1; `.producesRelativePathURLs` not needed |
| Per-file size | `URL.resourceValues(forKeys: [.totalFileAllocatedSizeKey, .fileSizeKey, .isDirectoryKey, .contentAccessDateKey, .contentModificationDateKey])` | `totalFileAllocatedSizeKey` matches Finder's "Size on disk" closer than `fileSizeKey` |
| Folder picker | `NSOpenPanel` (AppKit, used inside SwiftUI via wrapping) | `canChooseDirectories=true, canChooseFiles=false` |
| Open System Settings → Privacy → FDA | `NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!)` | Sonoma still respects this URL scheme |
| Log | `OSLog` / `Logger(subsystem:category:)` | Visible in Console.app + Xcode |
| Concurrency | `Task`, `TaskGroup`, `AsyncStream` | No GCD, no Combine |

---

## Full Disk Access Permission Flow (UX)

```
launch
  │
  ▼
ContentView checks PermissionChecker.hasFullDiskAccess()
  │
  ├── true  ─► ScanView
  │
  └── false ─► PermissionGateView
                │  ┌─────────────────────────────────────────────────┐
                │  │ "Loft needs Full Disk Access to scan your Mac." │
                │  │  1. Click below to open System Settings.        │
                │  │  2. Find "Loft" in the list, toggle it ON.      │
                │  │  3. Quit & reopen Loft.                         │
                │  │  [ Open System Settings ]    [ Re-check ]       │
                │  └─────────────────────────────────────────────────┘
                │  Re-check button calls hasFullDiskAccess() again.
                │  No auto-poll — TCC requires re-launch anyway, but
                │  re-check is there so the user can verify before
                │  quitting.
                ▼
              (after user grants + relaunches)
                ScanView appears.
```

**Detection implementation:** `try Data(contentsOf: URL(fileURLWithPath: NSString("~/Library/Safari/Bookmarks.plist").expandingTildeInPath))`. Catch `NSError` with code 257 (`NSFileReadNoPermissionError`) ⇒ not granted. Any other success/error ⇒ assume granted (file may be absent for users who never used Safari, in which case we fall back to probing `~/Library/Mail`). If both probes are absent, we default to "granted" and let the scanner surface real per-path errors.

---

## Tasks

### Task 1: Bootstrap Xcode project

This is the only manual step. The user runs Xcode; we don't write `.pbxproj` by hand.

**Files:**
- Create (via Xcode GUI): `/Users/alden/Desktop/Project/loft/Loft.xcodeproj`
- Create: `/Users/alden/Desktop/Project/loft/.gitignore`

- [ ] **Step 1: Tell user to create the project in Xcode**

Print these instructions verbatim and wait for the user to confirm:

> 1. Open Xcode → File → New → Project…
> 2. Choose **macOS** tab → **App** → Next.
> 3. Product Name: `Loft`. Team: your personal team (or "None"). Organization Identifier: `com.daangn.alden`. Bundle Identifier auto-fills to `com.daangn.alden.Loft`.
> 4. Interface: **SwiftUI**. Language: **Swift**. Storage: **None**. Tests: **Include Tests**. Uncheck "Use Core Data".
> 5. Click Next → save inside `/Users/alden/Desktop/Project/loft/` (so the resulting folder is `/Users/alden/Desktop/Project/loft/Loft.xcodeproj`, not nested in a subfolder). When the dialog asks "Create Git repository on my Mac", **uncheck it** (we'll `git init` ourselves).
> 6. After it opens, in the project editor:
>    - Set **Minimum Deployments → macOS** to **14.0**.
>    - Targets → Loft → **Signing & Capabilities** → **remove the "App Sandbox" capability** if present.
>    - Confirm **Hardened Runtime** stays ON.
> 7. Build once (⌘B) to confirm the empty template runs. Reply "done" when built.

- [ ] **Step 2: Wait for "done" from user**

Do not proceed until confirmation.

- [ ] **Step 3: Initialize git and write .gitignore**

Create `/Users/alden/Desktop/Project/loft/.gitignore`:

```gitignore
# Xcode
build/
DerivedData/
*.xcuserstate
xcuserdata/
*.xcworkspace/xcuserdata/
.swiftpm/

# macOS
.DS_Store

# Swift Package Manager
Packages/
.build/
Package.resolved

# Misc
*.log
```

Run:
```bash
cd /Users/alden/Desktop/Project/loft && git init && git add .gitignore docs/ && git commit -m "chore: initial repo with .gitignore and M1 plan"
```

- [ ] **Step 4: Commit Xcode template**

Run:
```bash
cd /Users/alden/Desktop/Project/loft && git add Loft.xcodeproj Loft/ LoftTests/ && git commit -m "chore: scaffold Xcode SwiftUI app from template"
```

Expected: commit succeeds; `git status` clean.

---

### Task 2: `FileNode` model + tests

**Files:**
- Create: `Loft/Models/FileNode.swift`
- Create: `LoftTests/FileNodeTests.swift`

- [ ] **Step 1: Write failing test**

`LoftTests/FileNodeTests.swift`:

```swift
import XCTest
@testable import Loft

final class FileNodeTests: XCTestCase {
    func test_totalSize_sumsLeafSizes() {
        let leafA = FileNode(url: URL(fileURLWithPath: "/tmp/a"), name: "a", isDirectory: false, size: 100, modifiedAt: nil, accessedAt: nil, children: [])
        let leafB = FileNode(url: URL(fileURLWithPath: "/tmp/b"), name: "b", isDirectory: false, size: 250, modifiedAt: nil, accessedAt: nil, children: [])
        let dir = FileNode(url: URL(fileURLWithPath: "/tmp"), name: "tmp", isDirectory: true, size: 0, modifiedAt: nil, accessedAt: nil, children: [leafA, leafB])
        XCTAssertEqual(dir.totalSize, 350)
    }

    func test_totalSize_emptyDirectoryIsZero() {
        let dir = FileNode(url: URL(fileURLWithPath: "/tmp/empty"), name: "empty", isDirectory: true, size: 0, modifiedAt: nil, accessedAt: nil, children: [])
        XCTAssertEqual(dir.totalSize, 0)
    }

    func test_fileCount_countsLeavesRecursively() {
        let leaf = FileNode(url: URL(fileURLWithPath: "/tmp/a"), name: "a", isDirectory: false, size: 1, modifiedAt: nil, accessedAt: nil, children: [])
        let inner = FileNode(url: URL(fileURLWithPath: "/tmp/inner"), name: "inner", isDirectory: true, size: 0, modifiedAt: nil, accessedAt: nil, children: [leaf, leaf])
        let outer = FileNode(url: URL(fileURLWithPath: "/tmp"), name: "tmp", isDirectory: true, size: 0, modifiedAt: nil, accessedAt: nil, children: [inner, leaf])
        XCTAssertEqual(outer.fileCount, 3)
    }
}
```

- [ ] **Step 2: Run, verify failure**

Run in Xcode: ⌘U on `LoftTests`.
Expected: `FileNodeTests` not compiling — `FileNode` undefined.

- [ ] **Step 3: Implement `FileNode`**

`Loft/Models/FileNode.swift`:

```swift
import Foundation

struct FileNode: Identifiable, Hashable {
    let id: URL
    let url: URL
    let name: String
    let isDirectory: Bool
    let size: Int64
    let modifiedAt: Date?
    let accessedAt: Date?
    let children: [FileNode]

    init(url: URL, name: String, isDirectory: Bool, size: Int64, modifiedAt: Date?, accessedAt: Date?, children: [FileNode]) {
        self.id = url
        self.url = url
        self.name = name
        self.isDirectory = isDirectory
        self.size = size
        self.modifiedAt = modifiedAt
        self.accessedAt = accessedAt
        self.children = children
    }

    var totalSize: Int64 {
        isDirectory ? children.reduce(0) { $0 + $1.totalSize } : size
    }

    var fileCount: Int {
        isDirectory ? children.reduce(0) { $0 + $1.fileCount } : 1
    }
}
```

- [ ] **Step 4: Re-run tests, verify pass**

Run: ⌘U.
Expected: 3 tests pass.

- [ ] **Step 5: Commit**

```bash
cd /Users/alden/Desktop/Project/loft && git add Loft/Models/FileNode.swift LoftTests/FileNodeTests.swift && git commit -m "feat(model): add FileNode with totalSize and fileCount"
```

---

### Task 3: `ScanProgress` model

**Files:**
- Create: `Loft/Models/ScanProgress.swift`

No tests — this is a pure DTO and adding tests for it would just re-state the struct. Tests appear in Task 5 where it's actually used.

- [ ] **Step 1: Implement**

`Loft/Models/ScanProgress.swift`:

```swift
import Foundation

struct ScanProgress: Equatable {
    let filesSeen: Int
    let bytesSeen: Int64
    let currentPath: String
}
```

- [ ] **Step 2: Build to confirm it compiles**

Run: ⌘B. Expected: build succeeds.

- [ ] **Step 3: Commit**

```bash
cd /Users/alden/Desktop/Project/loft && git add Loft/Models/ScanProgress.swift && git commit -m "feat(model): add ScanProgress event"
```

---

### Task 4: `PermissionChecker` service

**Files:**
- Create: `Loft/Services/PermissionChecker.swift`
- Create: `LoftTests/PermissionCheckerTests.swift`

- [ ] **Step 1: Write failing test for the deep-link URL**

`LoftTests/PermissionCheckerTests.swift`:

```swift
import XCTest
@testable import Loft

final class PermissionCheckerTests: XCTestCase {
    func test_systemSettingsURL_pointsToFullDiskAccessPane() {
        let url = PermissionChecker.systemSettingsURL
        XCTAssertEqual(url.absoluteString, "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")
    }
}
```

- [ ] **Step 2: Run, verify failure**

Expected: `PermissionChecker` undefined.

- [ ] **Step 3: Implement `PermissionChecker`**

`Loft/Services/PermissionChecker.swift`:

```swift
import Foundation
import AppKit

enum PermissionChecker {
    static let systemSettingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!

    /// Probes a TCC-protected location to infer Full Disk Access status.
    /// The Safari bookmarks file is read-protected without FDA on every modern macOS.
    /// Falls back to ~/Library/Mail; if both are absent, returns true (best we can do without the user trying a real scan).
    static func hasFullDiskAccess() -> Bool {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let probes = [
            home.appendingPathComponent("Library/Safari/Bookmarks.plist"),
            home.appendingPathComponent("Library/Mail")
        ]

        for probe in probes {
            guard FileManager.default.fileExists(atPath: probe.path) else { continue }
            do {
                if probe.hasDirectoryPath {
                    _ = try FileManager.default.contentsOfDirectory(atPath: probe.path)
                } else {
                    _ = try Data(contentsOf: probe, options: .alwaysMapped)
                }
                return true
            } catch let error as NSError where error.code == NSFileReadNoPermissionError {
                return false
            } catch {
                // Other errors (e.g. file-locked) — treat as undetermined and try the next probe.
                continue
            }
        }
        return true
    }

    static func openSystemSettings() {
        NSWorkspace.shared.open(systemSettingsURL)
    }
}
```

- [ ] **Step 4: Run tests, verify pass**

Run: ⌘U. Expected: pass.

- [ ] **Step 5: Commit**

```bash
cd /Users/alden/Desktop/Project/loft && git add Loft/Services/PermissionChecker.swift LoftTests/PermissionCheckerTests.swift && git commit -m "feat(service): add PermissionChecker for FDA detection"
```

---

### Task 5: `DiskScanner` service — happy path

**Files:**
- Create: `Loft/Services/DiskScanner.swift`
- Create: `LoftTests/DiskScannerTests.swift`

We test against a real temporary directory. No mocking — the file system is the dependency we care about.

- [ ] **Step 1: Write failing test**

`LoftTests/DiskScannerTests.swift`:

```swift
import XCTest
@testable import Loft

final class DiskScannerTests: XCTestCase {
    var tmpRoot: URL!

    override func setUpWithError() throws {
        tmpRoot = FileManager.default.temporaryDirectory.appendingPathComponent("loft-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tmpRoot, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: tmpRoot)
    }

    func test_scan_returnsTreeWithCorrectFileCountAndSize() async throws {
        // tmpRoot/a.txt (10 bytes), tmpRoot/sub/b.txt (20 bytes), tmpRoot/sub/c.txt (30 bytes)
        try Data(repeating: 0x41, count: 10).write(to: tmpRoot.appendingPathComponent("a.txt"))
        let sub = tmpRoot.appendingPathComponent("sub")
        try FileManager.default.createDirectory(at: sub, withIntermediateDirectories: true)
        try Data(repeating: 0x42, count: 20).write(to: sub.appendingPathComponent("b.txt"))
        try Data(repeating: 0x43, count: 30).write(to: sub.appendingPathComponent("c.txt"))

        let scanner = DiskScanner()
        let root = try await scanner.scan(root: tmpRoot, progress: nil)

        XCTAssertTrue(root.isDirectory)
        XCTAssertEqual(root.fileCount, 3)
        XCTAssertEqual(root.totalSize, 60)
        XCTAssertEqual(root.children.count, 2)  // a.txt + sub/
    }

    func test_scan_emptyDirectoryReturnsEmptyChildren() async throws {
        let scanner = DiskScanner()
        let root = try await scanner.scan(root: tmpRoot, progress: nil)
        XCTAssertEqual(root.children.count, 0)
        XCTAssertEqual(root.fileCount, 0)
        XCTAssertEqual(root.totalSize, 0)
    }
}
```

- [ ] **Step 2: Run, verify failure**

Expected: `DiskScanner` undefined.

- [ ] **Step 3: Implement `DiskScanner`**

`Loft/Services/DiskScanner.swift`:

```swift
import Foundation

actor DiskScanner {
    enum ScanError: Error {
        case rootNotADirectory(URL)
    }

    private static let resourceKeys: Set<URLResourceKey> = [
        .isDirectoryKey,
        .totalFileAllocatedSizeKey,
        .fileSizeKey,
        .contentModificationDateKey,
        .contentAccessDateKey,
        .nameKey
    ]

    func scan(root: URL, progress: AsyncStream<ScanProgress>.Continuation?) async throws -> FileNode {
        let resolved = root.resolvingSymlinksInPath()
        let values = try resolved.resourceValues(forKeys: Self.resourceKeys)
        guard values.isDirectory == true else {
            throw ScanError.rootNotADirectory(resolved)
        }

        var counter = Counter()
        let node = try walk(url: resolved, counter: &counter, progress: progress)
        progress?.finish()
        return node
    }

    private struct Counter {
        var files: Int = 0
        var bytes: Int64 = 0
    }

    private func walk(url: URL, counter: inout Counter, progress: AsyncStream<ScanProgress>.Continuation?) throws -> FileNode {
        let values = try url.resourceValues(forKeys: Self.resourceKeys)
        let name = values.name ?? url.lastPathComponent
        let isDir = values.isDirectory ?? false
        let modified = values.contentModificationDate
        let accessed = values.contentAccessDate

        guard isDir else {
            let size = Int64(values.totalFileAllocatedSize ?? values.fileSize ?? 0)
            counter.files += 1
            counter.bytes += size
            if counter.files % 200 == 0 {
                progress?.yield(ScanProgress(filesSeen: counter.files, bytesSeen: counter.bytes, currentPath: url.path))
            }
            return FileNode(url: url, name: name, isDirectory: false, size: size, modifiedAt: modified, accessedAt: accessed, children: [])
        }

        var children: [FileNode] = []
        let contents: [URL]
        do {
            contents = try FileManager.default.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: Array(Self.resourceKeys),
                options: [.skipsHiddenFiles, .skipsPackageDescendants]
            )
        } catch {
            // Permission error or transient I/O — record an empty directory rather than failing the whole scan.
            return FileNode(url: url, name: name, isDirectory: true, size: 0, modifiedAt: modified, accessedAt: accessed, children: [])
        }

        for child in contents {
            do {
                children.append(try walk(url: child, counter: &counter, progress: progress))
            } catch {
                // Skip unreadable child but keep going.
                continue
            }
        }
        return FileNode(url: url, name: name, isDirectory: true, size: 0, modifiedAt: modified, accessedAt: accessed, children: children)
    }
}
```

- [ ] **Step 4: Run tests, verify pass**

Expected: both tests pass.

- [ ] **Step 5: Commit**

```bash
cd /Users/alden/Desktop/Project/loft && git add Loft/Services/DiskScanner.swift LoftTests/DiskScannerTests.swift && git commit -m "feat(service): add DiskScanner with recursive async walk"
```

---

### Task 6: `DiskScanner` progress stream test

**Files:**
- Modify: `LoftTests/DiskScannerTests.swift` (append one test)

- [ ] **Step 1: Add the test**

Append to `DiskScannerTests`:

```swift
func test_scan_emitsProgressEvents() async throws {
    // 250 files so we cross the 200-file emission threshold at least once.
    for i in 0..<250 {
        try Data(repeating: UInt8(i % 256), count: 4).write(to: tmpRoot.appendingPathComponent("f\(i).bin"))
    }

    let (stream, continuation) = AsyncStream<ScanProgress>.makeStream()

    async let collect: [ScanProgress] = {
        var collected: [ScanProgress] = []
        for await event in stream { collected.append(event) }
        return collected
    }()

    let scanner = DiskScanner()
    _ = try await scanner.scan(root: tmpRoot, progress: continuation)
    let events = await collect

    XCTAssertFalse(events.isEmpty, "expected at least one progress event for 250 files")
    XCTAssertTrue(events.contains { $0.filesSeen == 200 })
}
```

- [ ] **Step 2: Run, verify pass**

Run: ⌘U. Expected: pass.

- [ ] **Step 3: Commit**

```bash
cd /Users/alden/Desktop/Project/loft && git add LoftTests/DiskScannerTests.swift && git commit -m "test(service): verify DiskScanner emits progress events"
```

---

### Task 7: `ScanLogger` (OSLog wrapper)

**Files:**
- Create: `Loft/Services/ScanLogger.swift`

No tests — it's a thin `os.Logger` wrapper. Behaviour is "lines appear in Console.app", which can't be unit-tested cheaply.

- [ ] **Step 1: Implement**

`Loft/Services/ScanLogger.swift`:

```swift
import Foundation
import OSLog

enum ScanLogger {
    private static let logger = Logger(subsystem: "com.daangn.alden.Loft", category: "scan")

    static func info(_ message: String) {
        logger.info("\(message, privacy: .public)")
    }

    static func error(_ message: String) {
        logger.error("\(message, privacy: .public)")
    }

    /// Pretty-prints a FileNode tree to stdout for M1 console verification.
    static func dump(_ node: FileNode, indent: Int = 0, maxDepth: Int = 4) {
        let pad = String(repeating: "  ", count: indent)
        let kind = node.isDirectory ? "📁" : "📄"
        let size = ByteCountFormatter.string(fromByteCount: node.totalSize, countStyle: .file)
        print("\(pad)\(kind) \(node.name) — \(size) (\(node.fileCount) files)")
        guard indent < maxDepth else { return }
        for child in node.children.sorted(by: { $0.totalSize > $1.totalSize }).prefix(20) {
            dump(child, indent: indent + 1, maxDepth: maxDepth)
        }
    }
}
```

- [ ] **Step 2: Build to confirm**

Run: ⌘B. Expected: success.

- [ ] **Step 3: Commit**

```bash
cd /Users/alden/Desktop/Project/loft && git add Loft/Services/ScanLogger.swift && git commit -m "feat(service): add ScanLogger with OSLog and tree dump"
```

---

### Task 8: `ScanViewModel`

**Files:**
- Create: `Loft/ViewModels/ScanViewModel.swift`

- [ ] **Step 1: Implement**

`Loft/ViewModels/ScanViewModel.swift`:

```swift
import Foundation
import AppKit

@MainActor
final class ScanViewModel: ObservableObject {
    enum State: Equatable {
        case idle
        case scanning(ScanProgress)
        case done(FileNode)
        case failed(String)
    }

    @Published private(set) var state: State = .idle
    private var task: Task<Void, Never>?

    func pickFolderAndScan() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Scan"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        scan(root: url)
    }

    func cancel() {
        task?.cancel()
        task = nil
        state = .idle
    }

    private func scan(root rootURL: URL) {
        task?.cancel()
        state = .scanning(ScanProgress(filesSeen: 0, bytesSeen: 0, currentPath: rootURL.path))

        task = Task { [weak self] in
            let scanner = DiskScanner()
            let (stream, continuation) = AsyncStream<ScanProgress>.makeStream()

            // Forward progress to UI.
            let progressTask = Task { @MainActor [weak self] in
                for await event in stream {
                    self?.state = .scanning(event)
                }
            }

            do {
                let rootNode = try await scanner.scan(root: rootURL, progress: continuation)
                progressTask.cancel()
                ScanLogger.info("Scan complete: \(rootNode.fileCount) files, \(rootNode.totalSize) bytes")
                ScanLogger.dump(rootNode)
                await MainActor.run { self?.state = .done(rootNode) }
            } catch {
                progressTask.cancel()
                ScanLogger.error("Scan failed: \(error.localizedDescription)")
                await MainActor.run { self?.state = .failed(error.localizedDescription) }
            }
        }
    }
}
```

- [ ] **Step 2: Build**

Run: ⌘B. Expected: success.

- [ ] **Step 3: Commit**

```bash
cd /Users/alden/Desktop/Project/loft && git add Loft/ViewModels/ScanViewModel.swift && git commit -m "feat(viewmodel): add ScanViewModel with folder picker + cancel"
```

---

### Task 9: `PermissionGateView`

**Files:**
- Create: `Loft/Views/PermissionGateView.swift`

- [ ] **Step 1: Implement**

`Loft/Views/PermissionGateView.swift`:

```swift
import SwiftUI

struct PermissionGateView: View {
    let onRecheck: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "lock.shield")
                .resizable()
                .scaledToFit()
                .frame(width: 64, height: 64)
                .foregroundStyle(.tint)

            Text("Loft needs Full Disk Access")
                .font(.title2.weight(.semibold))

            VStack(alignment: .leading, spacing: 8) {
                Label("Click below to open System Settings.", systemImage: "1.circle")
                Label("Find Loft in the list and toggle it ON.", systemImage: "2.circle")
                Label("Quit and reopen Loft.", systemImage: "3.circle")
            }
            .font(.body)

            HStack(spacing: 12) {
                Button("Open System Settings") {
                    PermissionChecker.openSystemSettings()
                }
                .buttonStyle(.borderedProminent)
                Button("Re-check", action: onRecheck)
                    .buttonStyle(.bordered)
            }
        }
        .padding(40)
        .frame(minWidth: 480, minHeight: 360)
    }
}

#Preview {
    PermissionGateView(onRecheck: {})
}
```

- [ ] **Step 2: Verify in SwiftUI preview**

In Xcode, open the file and click the preview canvas play button. Expected: layout renders.

- [ ] **Step 3: Commit**

```bash
cd /Users/alden/Desktop/Project/loft && git add Loft/Views/PermissionGateView.swift && git commit -m "feat(ui): add PermissionGateView for FDA flow"
```

---

### Task 10: `ScanView`

**Files:**
- Create: `Loft/Views/ScanView.swift`

- [ ] **Step 1: Implement**

`Loft/Views/ScanView.swift`:

```swift
import SwiftUI

struct ScanView: View {
    @StateObject private var vm = ScanViewModel()

    var body: some View {
        VStack(spacing: 24) {
            switch vm.state {
            case .idle:
                idleView
            case .scanning(let progress):
                scanningView(progress)
            case .done(let root):
                doneView(root)
            case .failed(let message):
                failedView(message)
            }
        }
        .padding(40)
        .frame(minWidth: 520, minHeight: 360)
    }

    private var idleView: some View {
        VStack(spacing: 16) {
            Image(systemName: "folder.badge.questionmark")
                .resizable().scaledToFit().frame(width: 56, height: 56)
                .foregroundStyle(.tint)
            Text("Pick a folder to scan").font(.title3.weight(.semibold))
            Button("Choose Folder…") { vm.pickFolderAndScan() }
                .buttonStyle(.borderedProminent)
        }
    }

    private func scanningView(_ progress: ScanProgress) -> some View {
        VStack(spacing: 12) {
            ProgressView()
            Text("Scanning…").font(.title3.weight(.semibold))
            Text("\(progress.filesSeen) files · \(ByteCountFormatter.string(fromByteCount: progress.bytesSeen, countStyle: .file))")
                .monospacedDigit()
            Text(progress.currentPath)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
            Button("Cancel") { vm.cancel() }
        }
    }

    private func doneView(_ root: FileNode) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark.seal.fill")
                .resizable().scaledToFit().frame(width: 48, height: 48)
                .foregroundStyle(.green)
            Text("Scan complete").font(.title3.weight(.semibold))
            Text("\(root.fileCount) files · \(ByteCountFormatter.string(fromByteCount: root.totalSize, countStyle: .file))")
                .monospacedDigit()
            Text("Tree printed to Xcode console.")
                .font(.caption).foregroundStyle(.secondary)
            Button("Scan Another Folder") { vm.pickFolderAndScan() }
                .buttonStyle(.borderedProminent)
        }
    }

    private func failedView(_ message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .resizable().scaledToFit().frame(width: 48, height: 48)
                .foregroundStyle(.orange)
            Text("Scan failed").font(.title3.weight(.semibold))
            Text(message).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button("Try Again") { vm.pickFolderAndScan() }
                .buttonStyle(.borderedProminent)
        }
    }
}

#Preview { ScanView() }
```

- [ ] **Step 2: Build**

Run: ⌘B.

- [ ] **Step 3: Commit**

```bash
cd /Users/alden/Desktop/Project/loft && git add Loft/Views/ScanView.swift && git commit -m "feat(ui): add ScanView with idle/scanning/done/failed states"
```

---

### Task 11: `ContentView` routing

**Files:**
- Modify: `Loft/ContentView.swift` (replace the Xcode template content)

- [ ] **Step 1: Replace `ContentView`**

Open `Loft/ContentView.swift` in Xcode and replace the entire file with:

```swift
import SwiftUI

struct ContentView: View {
    @State private var hasFDA: Bool = PermissionChecker.hasFullDiskAccess()

    var body: some View {
        Group {
            if hasFDA {
                ScanView()
            } else {
                PermissionGateView(onRecheck: { hasFDA = PermissionChecker.hasFullDiskAccess() })
            }
        }
    }
}

#Preview { ContentView() }
```

- [ ] **Step 2: Build**

Run: ⌘B. Expected: success.

- [ ] **Step 3: Commit**

```bash
cd /Users/alden/Desktop/Project/loft && git add Loft/ContentView.swift && git commit -m "feat(ui): route ContentView between PermissionGate and Scan"
```

---

### Task 12: Window sizing in `LoftApp`

**Files:**
- Modify: `Loft/LoftApp.swift`

- [ ] **Step 1: Replace `LoftApp.swift`**

```swift
import SwiftUI

@main
struct LoftApp: App {
    var body: some Scene {
        WindowGroup("Loft") {
            ContentView()
        }
        .windowResizability(.contentSize)
        .defaultSize(width: 640, height: 460)
    }
}
```

- [ ] **Step 2: Build and run from Xcode (⌘R)**

Expected: window appears, either showing PermissionGateView or ScanView depending on current FDA status for Xcode.

- [ ] **Step 3: Commit**

```bash
cd /Users/alden/Desktop/Project/loft && git add Loft/LoftApp.swift && git commit -m "feat(app): set window title and default size"
```

---

### Task 13: Manual end-to-end verification

This is the M1 acceptance gate. No code; just running the app.

- [ ] **Step 1: Confirm the permission gate appears**

If FDA is not granted to Xcode (or to the built `.app`), launch should show `PermissionGateView`. If FDA is already granted, skip to Step 3.

Expected behaviour:
- Lock-shield icon, three numbered steps, two buttons.
- "Open System Settings" launches System Settings → Privacy & Security → Full Disk Access pane.

- [ ] **Step 2: Grant FDA, relaunch, confirm gate disappears**

After toggling Loft (or Xcode, while developing) ON in the FDA pane, quit and re-run. `ScanView` should appear.

- [ ] **Step 3: Pick `~/Documents` (or any folder) and run a scan**

Click "Choose Folder…" → pick `~/Documents`. Expected:
- Spinner + "Scanning…" with rolling file count and current path.
- After completion, "Scan complete" with file count and total size.
- Xcode console contains a tree dump like:
  ```
  📁 Documents — 4.2 GB (12,038 files)
    📁 Projects — 3.1 GB (9,401 files)
      📁 some-repo — 2.4 GB (8,002 files)
      ...
  ```

- [ ] **Step 4: Sanity-check numbers**

In Finder, `cmd-I` on `~/Documents`. The "Calculating size…" total should roughly match Loft's reported total (within a few percent — `totalFileAllocatedSize` differs slightly from Finder's logical size, that's fine).

- [ ] **Step 5: Try a folder you don't have permission for**

Pick `/Library/Application Support` (or anywhere FDA-restricted that Loft itself shouldn't have access to). Expected: scan completes without crashing; subdirectories that fail to enumerate appear as empty folders in the tree (this is the documented behaviour of the `catch` branches in `DiskScanner.walk`).

- [ ] **Step 6: Report back**

Report file count, total size, and scan duration for `~/Documents` (or whichever folder you picked) so we can sanity-check before moving to M2.

- [ ] **Step 7: Tag the milestone**

```bash
cd /Users/alden/Desktop/Project/loft && git tag m1-complete && git log --oneline | head -20
```

---

## Acceptance Criteria for M1

1. App builds and launches with no warnings (other than the unsandboxed-Mac default warnings).
2. PermissionGateView correctly appears when FDA is missing and disappears after grant + relaunch.
3. `DiskScannerTests` passes locally.
4. `FileNodeTests` passes locally.
5. `PermissionCheckerTests` passes locally.
6. End-to-end scan of `~/Documents` completes and dumps a tree to the Xcode console with non-trivial children sorted by size.
7. UI does not freeze during scan (cancel button remains responsive).
8. Commit history is linear with one logical change per commit.

Once all eight pass, request user sign-off before opening the M2 plan.
