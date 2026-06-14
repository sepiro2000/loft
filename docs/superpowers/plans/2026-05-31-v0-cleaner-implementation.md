# Loft V0 Cleaner Implementation Plan

> **HISTORICAL — superseded.** This implemented the 4-category cleanup module (`CleanupCategory`, `CleanupItem`, 4 detectors, `CleanupAnalyzer`, `CleanupViewModel`). Hours later the product was pivoted to Storage Explainer; those types were deleted in favour of `StorageCategory` / `StorageItem` / scanners under `Loft/Scanners/`. For current architecture see [`docs/ARCHITECTURE.md`](../../ARCHITECTURE.md).

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the M1 scan-only skeleton with a working cleaner: 4 cleanup categories (System Caches, Xcode DerivedData, Old Downloads, Node Modules), a categorized dashboard, per-item review, Move-to-Trash with confirmation, and an operations log. No FDA launch gate.

**Architecture:** Spec: `docs/superpowers/specs/2026-05-31-loft-cleaner-design.md`. Three-layer SwiftUI (Models / Services + Detectors / Views + ViewModels). Detectors are non-throwing — they catch internally and report `permissionDenied` / `scanError` on the `CategoryReport`. `CleanupAnalyzer` orchestrates them in parallel via `TaskGroup` and streams reports back via `AsyncStream`. Delete operations go through `TrashService` (`NSWorkspace.recycle`) and `OperationLogger` (appends to `~/Library/Logs/Loft/operations.log`). All M1 ScanView / PermissionGate UI is removed.

**Tech Stack:** Same as M1 — Swift 5.9+, SwiftUI, AppKit (`NSWorkspace`, `NSOpenPanel`), Foundation (`FileManager`, `URLResourceValues`), `OSLog`, Swift Concurrency. macOS 14+. xcodegen for project regen. App Sandbox **off**, Hardened Runtime **on**.

---

## File Structure

```
Loft/
├── Models/
│   ├── FileNode.swift              (existing — reused)
│   ├── ScanProgress.swift           (existing — reused)
│   ├── CleanupCategory.swift        (NEW)
│   ├── CleanupItem.swift            (NEW)
│   └── CategoryReport.swift         (NEW)
├── Services/
│   ├── PermissionChecker.swift      (existing — unchanged code, just no longer gates launch)
│   ├── DiskScanner.swift            (existing — reused)
│   ├── ScanLogger.swift             (existing — reused)
│   ├── CleanupAnalyzer.swift        (NEW)
│   ├── TrashService.swift           (NEW)
│   └── OperationLogger.swift        (NEW)
├── Detectors/
│   ├── CleanupDetector.swift        (NEW)
│   ├── CacheDetector.swift          (NEW)
│   ├── DerivedDataDetector.swift    (NEW)
│   ├── OldDownloadsDetector.swift   (NEW)
│   └── NodeModulesDetector.swift    (NEW)
├── ViewModels/
│   └── CleanupViewModel.swift       (NEW — replaces ScanViewModel)
└── Views/
    ├── ContentView.swift            (REPLACE — straight to DashboardView)
    ├── DashboardView.swift          (NEW)
    ├── CategoryDetailView.swift     (NEW)
    ├── ConfirmDeleteSheet.swift     (NEW)
    └── PermissionBanner.swift       (NEW)
```

**Deleted from M1:**
- `Loft/Views/ScanView.swift`
- `Loft/Views/PermissionGateView.swift`
- `Loft/ViewModels/ScanViewModel.swift`

---

## Task 1: Remove M1 UI files + reset ContentView placeholder

We start by clearing the old surface so subsequent tasks don't have to navigate around it. The new `ContentView` body is filled in by Task 18; here we just reduce it to an empty stub that compiles.

**Files:**
- Delete: `Loft/Views/ScanView.swift`
- Delete: `Loft/Views/PermissionGateView.swift`
- Delete: `Loft/ViewModels/ScanViewModel.swift`
- Modify: `Loft/ContentView.swift`

- [ ] **Step 1: Replace `ContentView.swift` with a stub**

```swift
import SwiftUI

struct ContentView: View {
    var body: some View {
        Text("Loft V0 — implementation in progress")
            .padding()
    }
}

#Preview { ContentView() }
```

- [ ] **Step 2: Delete the three M1 files**

```bash
rm Loft/Views/ScanView.swift Loft/Views/PermissionGateView.swift Loft/ViewModels/ScanViewModel.swift
```

- [ ] **Step 3: Regenerate the Xcode project and verify build**

```bash
xcodegen generate && xcodebuild -project Loft.xcodeproj -scheme Loft build 2>&1 | tail -3
```

Expected: `** BUILD SUCCEEDED **`.

- [ ] **Step 4: Leave changes uncommitted**

Per the user's preference, do not commit. The next tasks add files that we batch commit when the user asks. Run `git status` to confirm staging is clean and report progress.

---

## Task 2: `CleanupCategory` model + tests

**Files:**
- Create: `Loft/Models/CleanupCategory.swift`
- Create: `LoftTests/CleanupCategoryTests.swift`

- [ ] **Step 1: Write the failing test**

`LoftTests/CleanupCategoryTests.swift`:

```swift
import XCTest
@testable import Loft

final class CleanupCategoryTests: XCTestCase {
    func test_allCases_haveDistinctDisplayNames() {
        let names = CleanupCategory.allCases.map(\.displayName)
        XCTAssertEqual(Set(names).count, names.count)
    }

    func test_allCases_haveNonEmptyMetadata() {
        for category in CleanupCategory.allCases {
            XCTAssertFalse(category.displayName.isEmpty, "\(category) missing displayName")
            XCTAssertFalse(category.iconSystemName.isEmpty, "\(category) missing iconSystemName")
            XCTAssertFalse(category.description.isEmpty, "\(category) missing description")
            XCTAssertFalse(category.safetyNote.isEmpty, "\(category) missing safetyNote")
        }
    }

    func test_id_matchesRawValue() {
        XCTAssertEqual(CleanupCategory.systemCaches.id, "systemCaches")
    }
}
```

- [ ] **Step 2: Run, verify failure (CleanupCategory not defined)**

```bash
xcodegen generate && xcodebuild -project Loft.xcodeproj -scheme Loft test 2>&1 | grep -E "error:" | head -3
```

Expected: `cannot find 'CleanupCategory' in scope`.

- [ ] **Step 3: Implement `CleanupCategory`**

`Loft/Models/CleanupCategory.swift`:

```swift
import Foundation

enum CleanupCategory: String, CaseIterable, Identifiable, Hashable, Sendable {
    case systemCaches
    case xcodeDerivedData
    case oldDownloads
    case nodeModules

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .systemCaches: return "System Caches"
        case .xcodeDerivedData: return "Xcode DerivedData"
        case .oldDownloads: return "Old Downloads"
        case .nodeModules: return "Node Modules"
        }
    }

    var iconSystemName: String {
        switch self {
        case .systemCaches: return "internaldrive"
        case .xcodeDerivedData: return "hammer"
        case .oldDownloads: return "arrow.down.circle"
        case .nodeModules: return "shippingbox"
        }
    }

    var description: String {
        switch self {
        case .systemCaches: return "Per-app cache directories under ~/Library/Caches."
        case .xcodeDerivedData: return "Build artifacts Xcode regenerates on the next build."
        case .oldDownloads: return "Top-level items in ~/Downloads not accessed in 30+ days."
        case .nodeModules: return "node_modules folders found in your code directories."
        }
    }

    var safetyNote: String {
        switch self {
        case .systemCaches: return "Safe — apps will regenerate caches as needed. Some apps may take slightly longer to start once."
        case .xcodeDerivedData: return "Safe — Xcode rebuilds this on the next build. First build after cleaning will be slower."
        case .oldDownloads: return "Review carefully — these are items you downloaded. Defaults to nothing selected."
        case .nodeModules: return "Review carefully — active projects need their node_modules. Defaults to nothing selected. Use `npm install` to restore."
        }
    }
}
```

- [ ] **Step 4: Re-run tests, verify pass**

Expected: 3 tests pass.

---

## Task 3: `CleanupItem` and `CategoryReport` models + tests

**Files:**
- Create: `Loft/Models/CleanupItem.swift`
- Create: `Loft/Models/CategoryReport.swift`
- Create: `LoftTests/CategoryReportTests.swift`

- [ ] **Step 1: Write the failing test**

`LoftTests/CategoryReportTests.swift`:

```swift
import XCTest
@testable import Loft

final class CategoryReportTests: XCTestCase {
    private func item(size: Int64) -> CleanupItem {
        CleanupItem(
            url: URL(fileURLWithPath: "/tmp/x-\(UUID().uuidString)"),
            displayName: "x",
            size: size,
            category: .systemCaches,
            lastAccessed: nil,
            subtitle: nil
        )
    }

    func test_report_totalSize_sumsItemSizes() {
        let report = CategoryReport(
            category: .systemCaches,
            items: [item(size: 100), item(size: 250)],
            permissionDenied: false,
            scanError: nil
        )
        XCTAssertEqual(report.totalSize, 350)
    }

    func test_report_id_equalsCategory() {
        let report = CategoryReport(category: .oldDownloads, items: [], permissionDenied: false, scanError: nil)
        XCTAssertEqual(report.id, .oldDownloads)
    }

    func test_report_emptyItems_totalSizeZero() {
        let report = CategoryReport(category: .nodeModules, items: [], permissionDenied: false, scanError: nil)
        XCTAssertEqual(report.totalSize, 0)
    }
}
```

- [ ] **Step 2: Run, verify failure**

Expected: `cannot find 'CleanupItem' in scope` and `cannot find 'CategoryReport' in scope`.

- [ ] **Step 3: Implement `CleanupItem`**

`Loft/Models/CleanupItem.swift`:

```swift
import Foundation

struct CleanupItem: Identifiable, Hashable, Sendable {
    let id: URL
    let url: URL
    let displayName: String
    let size: Int64
    let category: CleanupCategory
    let lastAccessed: Date?
    let subtitle: String?

    init(url: URL, displayName: String, size: Int64, category: CleanupCategory, lastAccessed: Date?, subtitle: String?) {
        self.id = url
        self.url = url
        self.displayName = displayName
        self.size = size
        self.category = category
        self.lastAccessed = lastAccessed
        self.subtitle = subtitle
    }
}
```

- [ ] **Step 4: Implement `CategoryReport`**

`Loft/Models/CategoryReport.swift`:

```swift
import Foundation

struct CategoryReport: Identifiable, Sendable {
    var id: CleanupCategory { category }
    let category: CleanupCategory
    let items: [CleanupItem]
    let permissionDenied: Bool
    let scanError: String?

    var totalSize: Int64 {
        items.reduce(0) { $0 + $1.size }
    }
}
```

- [ ] **Step 5: Re-run tests, verify pass**

Expected: 3 tests pass.

---

## Task 4: `CleanupDetector` protocol

**Files:**
- Create: `Loft/Detectors/CleanupDetector.swift`

- [ ] **Step 1: Implement the protocol**

`Loft/Detectors/CleanupDetector.swift`:

```swift
import Foundation

protocol CleanupDetector: Sendable {
    var category: CleanupCategory { get }
    func scan() async -> CategoryReport
}
```

No tests — it's a protocol declaration. The detector tests exercise concrete conformances.

- [ ] **Step 2: Build to verify**

```bash
xcodegen generate && xcodebuild -project Loft.xcodeproj -scheme Loft build 2>&1 | tail -3
```

Expected: build succeeds.

---

## Task 5: Test helper — `TempDirectoryFixture`

A reusable test helper that creates a temp dir at setUp and removes it at tearDown. Used by all detector tests.

**Files:**
- Create: `LoftTests/Helpers/TempDirectoryFixture.swift`

- [ ] **Step 1: Implement**

`LoftTests/Helpers/TempDirectoryFixture.swift`:

```swift
import Foundation

final class TempDirectoryFixture {
    let root: URL

    init() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("loft-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    deinit {
        try? FileManager.default.removeItem(at: root)
    }

    @discardableResult
    func writeFile(_ name: String, bytes: Int, in subdir: String? = nil) throws -> URL {
        let dirURL: URL
        if let subdir {
            dirURL = root.appendingPathComponent(subdir)
            try FileManager.default.createDirectory(at: dirURL, withIntermediateDirectories: true)
        } else {
            dirURL = root
        }
        let fileURL = dirURL.appendingPathComponent(name)
        try Data(repeating: 0x41, count: bytes).write(to: fileURL)
        return fileURL
    }

    @discardableResult
    func makeDirectory(_ relativePath: String) throws -> URL {
        let url = root.appendingPathComponent(relativePath)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    func setAccessDate(_ date: Date, on url: URL) throws {
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: url.path)
        // Note: contentAccessDate is harder to set programmatically — we use modificationDate as a proxy
        // and detectors that care about access date will document this.
    }
}
```

- [ ] **Step 2: Build to verify**

```bash
xcodegen generate && xcodebuild -project Loft.xcodeproj -scheme Loft build 2>&1 | tail -3
```

Expected: build succeeds. (The fixture file becomes part of LoftTests sources via xcodegen's recursive include.)

---

## Task 6: `CacheDetector` + tests

**Files:**
- Create: `Loft/Detectors/CacheDetector.swift`
- Create: `LoftTests/CacheDetectorTests.swift`

- [ ] **Step 1: Write the failing test**

`LoftTests/CacheDetectorTests.swift`:

```swift
import XCTest
@testable import Loft

final class CacheDetectorTests: XCTestCase {
    func test_scan_returnsOneItemPerSubdirectoryAboveMinSize() async throws {
        let fixture = try TempDirectoryFixture()
        // Big enough to exceed the test minSize (10 KB)
        try fixture.writeFile("file.bin", bytes: 20_000, in: "com.example.AppA")
        try fixture.writeFile("file.bin", bytes: 20_000, in: "com.example.AppB")

        let detector = CacheDetector(scanRoot: fixture.root, minItemSize: 10_000)
        let report = await detector.scan()

        XCTAssertEqual(report.category, .systemCaches)
        XCTAssertEqual(report.items.count, 2)
        XCTAssertFalse(report.permissionDenied)
        XCTAssertNil(report.scanError)
        XCTAssertTrue(report.items.contains { $0.displayName == "AppA" })
        XCTAssertTrue(report.items.contains { $0.displayName == "AppB" })
    }

    func test_scan_filtersOutSubdirectoriesBelowMinSize() async throws {
        let fixture = try TempDirectoryFixture()
        try fixture.writeFile("tiny.bin", bytes: 100, in: "com.example.Small")
        try fixture.writeFile("big.bin", bytes: 50_000, in: "com.example.Big")

        let detector = CacheDetector(scanRoot: fixture.root, minItemSize: 10_000)
        let report = await detector.scan()

        XCTAssertEqual(report.items.count, 1)
        XCTAssertEqual(report.items.first?.displayName, "Big")
    }

    func test_scan_missingRootReturnsEmptyReport() async throws {
        let detector = CacheDetector(
            scanRoot: URL(fileURLWithPath: "/does/not/exist/\(UUID().uuidString)"),
            minItemSize: 0
        )
        let report = await detector.scan()
        XCTAssertEqual(report.items.count, 0)
        XCTAssertFalse(report.permissionDenied)
    }
}
```

- [ ] **Step 2: Run, verify failure**

Expected: `cannot find 'CacheDetector' in scope`.

- [ ] **Step 3: Implement `CacheDetector`**

`Loft/Detectors/CacheDetector.swift`:

```swift
import Foundation

struct CacheDetector: CleanupDetector {
    let category: CleanupCategory = .systemCaches
    let scanRoot: URL
    let minItemSize: Int64

    init(
        scanRoot: URL? = nil,
        minItemSize: Int64 = 1_048_576  // 1 MB
    ) {
        if let scanRoot {
            self.scanRoot = scanRoot
        } else {
            self.scanRoot = FileManager.default
                .homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Caches")
        }
        self.minItemSize = minItemSize
    }

    func scan() async -> CategoryReport {
        guard FileManager.default.fileExists(atPath: scanRoot.path) else {
            return CategoryReport(category: category, items: [], permissionDenied: false, scanError: nil)
        }

        let subdirectories: [URL]
        do {
            subdirectories = try FileManager.default.contentsOfDirectory(
                at: scanRoot,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            ).filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
        } catch let error as NSError where error.code == NSFileReadNoPermissionError {
            return CategoryReport(category: category, items: [], permissionDenied: true, scanError: nil)
        } catch {
            return CategoryReport(category: category, items: [], permissionDenied: false, scanError: error.localizedDescription)
        }

        let scanner = DiskScanner()
        var items: [CleanupItem] = []
        for subdir in subdirectories {
            do {
                let node = try await scanner.scan(root: subdir, progress: nil)
                let size = node.totalSize
                guard size >= minItemSize else { continue }
                items.append(CleanupItem(
                    url: subdir,
                    displayName: prettyName(for: subdir),
                    size: size,
                    category: category,
                    lastAccessed: node.accessedAt,
                    subtitle: subdir.lastPathComponent
                ))
            } catch {
                continue
            }
        }
        items.sort { $0.size > $1.size }
        return CategoryReport(category: category, items: items, permissionDenied: false, scanError: nil)
    }

    private func prettyName(for url: URL) -> String {
        // "com.example.AppName" → "AppName" (last dotted segment), capitalised first letter.
        let raw = url.lastPathComponent
        if let last = raw.split(separator: ".").last, !last.isEmpty {
            return String(last)
        }
        return raw
    }
}
```

- [ ] **Step 4: Re-run tests, verify pass**

Expected: 3 tests pass.

---

## Task 7: `DerivedDataDetector` + tests

**Files:**
- Create: `Loft/Detectors/DerivedDataDetector.swift`
- Create: `LoftTests/DerivedDataDetectorTests.swift`

- [ ] **Step 1: Write the failing test**

`LoftTests/DerivedDataDetectorTests.swift`:

```swift
import XCTest
@testable import Loft

final class DerivedDataDetectorTests: XCTestCase {
    func test_scan_returnsOneItemPerProjectFolder() async throws {
        let fixture = try TempDirectoryFixture()
        try fixture.writeFile("Build/Products/Debug/binary", bytes: 5_000, in: "MyApp-abc123hashvalue")
        try fixture.writeFile("Build/Products/Debug/binary", bytes: 5_000, in: "OtherApp-xyz789hashvalue")

        let detector = DerivedDataDetector(scanRoot: fixture.root)
        let report = await detector.scan()

        XCTAssertEqual(report.category, .xcodeDerivedData)
        XCTAssertEqual(report.items.count, 2)
        XCTAssertTrue(report.items.contains { $0.displayName == "MyApp" })
        XCTAssertTrue(report.items.contains { $0.displayName == "OtherApp" })
    }

    func test_scan_missingRootReturnsEmptyReport() async throws {
        let detector = DerivedDataDetector(
            scanRoot: URL(fileURLWithPath: "/does/not/exist/\(UUID().uuidString)")
        )
        let report = await detector.scan()
        XCTAssertEqual(report.items.count, 0)
        XCTAssertFalse(report.permissionDenied)
    }
}
```

- [ ] **Step 2: Run, verify failure**

Expected: `cannot find 'DerivedDataDetector' in scope`.

- [ ] **Step 3: Implement `DerivedDataDetector`**

`Loft/Detectors/DerivedDataDetector.swift`:

```swift
import Foundation

struct DerivedDataDetector: CleanupDetector {
    let category: CleanupCategory = .xcodeDerivedData
    let scanRoot: URL

    init(scanRoot: URL? = nil) {
        if let scanRoot {
            self.scanRoot = scanRoot
        } else {
            self.scanRoot = FileManager.default
                .homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Developer/Xcode/DerivedData")
        }
    }

    func scan() async -> CategoryReport {
        guard FileManager.default.fileExists(atPath: scanRoot.path) else {
            return CategoryReport(category: category, items: [], permissionDenied: false, scanError: nil)
        }

        let projectDirs: [URL]
        do {
            projectDirs = try FileManager.default.contentsOfDirectory(
                at: scanRoot,
                includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey],
                options: [.skipsHiddenFiles]
            ).filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
        } catch let error as NSError where error.code == NSFileReadNoPermissionError {
            return CategoryReport(category: category, items: [], permissionDenied: true, scanError: nil)
        } catch {
            return CategoryReport(category: category, items: [], permissionDenied: false, scanError: error.localizedDescription)
        }

        let scanner = DiskScanner()
        var items: [CleanupItem] = []
        for dir in projectDirs {
            do {
                let node = try await scanner.scan(root: dir, progress: nil)
                items.append(CleanupItem(
                    url: dir,
                    displayName: projectName(from: dir.lastPathComponent),
                    size: node.totalSize,
                    category: category,
                    lastAccessed: node.modifiedAt,
                    subtitle: dir.lastPathComponent
                ))
            } catch {
                continue
            }
        }
        items.sort { $0.size > $1.size }
        return CategoryReport(category: category, items: items, permissionDenied: false, scanError: nil)
    }

    private func projectName(from folderName: String) -> String {
        // Xcode appends a 28-char hash suffix: "ProjectName-xxxxxxxxxxxxxxxxxxxxxxxxxxxx"
        // Strip the last "-<hash>" segment if it's >= 20 chars (heuristic).
        if let dashIndex = folderName.lastIndex(of: "-") {
            let suffix = folderName[folderName.index(after: dashIndex)...]
            if suffix.count >= 20 {
                return String(folderName[..<dashIndex])
            }
        }
        return folderName
    }
}
```

- [ ] **Step 4: Re-run tests, verify pass**

Expected: 2 tests pass.

---

## Task 8: `OldDownloadsDetector` + tests

**Files:**
- Create: `Loft/Detectors/OldDownloadsDetector.swift`
- Create: `LoftTests/OldDownloadsDetectorTests.swift`

- [ ] **Step 1: Write the failing test**

`LoftTests/OldDownloadsDetectorTests.swift`:

```swift
import XCTest
@testable import Loft

final class OldDownloadsDetectorTests: XCTestCase {
    func test_scan_includesItemsOlderThanThreshold() async throws {
        let fixture = try TempDirectoryFixture()
        let oldFile = try fixture.writeFile("old.bin", bytes: 1_000)
        let newFile = try fixture.writeFile("new.bin", bytes: 1_000)

        let oldDate = Date(timeIntervalSinceNow: -60 * 24 * 3600)  // 60 days ago
        let newDate = Date(timeIntervalSinceNow: -1 * 24 * 3600)   // 1 day ago
        try FileManager.default.setAttributes([.modificationDate: oldDate], ofItemAtPath: oldFile.path)
        try FileManager.default.setAttributes([.modificationDate: newDate], ofItemAtPath: newFile.path)

        let detector = OldDownloadsDetector(
            scanRoot: fixture.root,
            ageThresholdSeconds: 30 * 24 * 3600
        )
        let report = await detector.scan()

        XCTAssertEqual(report.items.count, 1)
        XCTAssertEqual(report.items.first?.displayName, "old.bin")
    }

    func test_scan_emptyDownloadsReturnsEmptyReport() async throws {
        let fixture = try TempDirectoryFixture()
        let detector = OldDownloadsDetector(scanRoot: fixture.root, ageThresholdSeconds: 30 * 24 * 3600)
        let report = await detector.scan()
        XCTAssertEqual(report.items.count, 0)
    }
}
```

- [ ] **Step 2: Run, verify failure**

Expected: `cannot find 'OldDownloadsDetector' in scope`.

- [ ] **Step 3: Implement `OldDownloadsDetector`**

`Loft/Detectors/OldDownloadsDetector.swift`:

```swift
import Foundation

struct OldDownloadsDetector: CleanupDetector {
    let category: CleanupCategory = .oldDownloads
    let scanRoot: URL
    let ageThresholdSeconds: TimeInterval

    init(
        scanRoot: URL? = nil,
        ageThresholdSeconds: TimeInterval = 30 * 24 * 3600
    ) {
        if let scanRoot {
            self.scanRoot = scanRoot
        } else {
            self.scanRoot = FileManager.default
                .homeDirectoryForCurrentUser
                .appendingPathComponent("Downloads")
        }
        self.ageThresholdSeconds = ageThresholdSeconds
    }

    func scan() async -> CategoryReport {
        guard FileManager.default.fileExists(atPath: scanRoot.path) else {
            return CategoryReport(category: category, items: [], permissionDenied: false, scanError: nil)
        }

        let entries: [URL]
        do {
            entries = try FileManager.default.contentsOfDirectory(
                at: scanRoot,
                includingPropertiesForKeys: [
                    .isDirectoryKey,
                    .contentModificationDateKey,
                    .contentAccessDateKey,
                    .totalFileAllocatedSizeKey,
                    .fileSizeKey
                ],
                options: [.skipsHiddenFiles]
            )
        } catch let error as NSError where error.code == NSFileReadNoPermissionError {
            return CategoryReport(category: category, items: [], permissionDenied: true, scanError: nil)
        } catch {
            return CategoryReport(category: category, items: [], permissionDenied: false, scanError: error.localizedDescription)
        }

        let cutoff = Date(timeIntervalSinceNow: -ageThresholdSeconds)
        let scanner = DiskScanner()
        var items: [CleanupItem] = []
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none

        for url in entries {
            let values = try? url.resourceValues(forKeys: [
                .isDirectoryKey, .contentModificationDateKey, .contentAccessDateKey,
                .totalFileAllocatedSizeKey, .fileSizeKey
            ])
            // Use access date if present, else modification date. Skip if neither.
            let referenceDate = values?.contentAccessDate ?? values?.contentModificationDate
            guard let referenceDate, referenceDate < cutoff else { continue }

            let size: Int64
            if values?.isDirectory == true {
                if let node = try? await scanner.scan(root: url, progress: nil) {
                    size = node.totalSize
                } else {
                    continue
                }
            } else {
                size = Int64(values?.totalFileAllocatedSize ?? values?.fileSize ?? 0)
            }

            items.append(CleanupItem(
                url: url,
                displayName: url.lastPathComponent,
                size: size,
                category: category,
                lastAccessed: referenceDate,
                subtitle: "Last accessed \(formatter.string(from: referenceDate))"
            ))
        }
        items.sort { $0.size > $1.size }
        return CategoryReport(category: category, items: items, permissionDenied: false, scanError: nil)
    }
}
```

- [ ] **Step 4: Re-run tests, verify pass**

Expected: 2 tests pass.

---

## Task 9: `NodeModulesDetector` + tests

**Files:**
- Create: `Loft/Detectors/NodeModulesDetector.swift`
- Create: `LoftTests/NodeModulesDetectorTests.swift`

- [ ] **Step 1: Write the failing test**

`LoftTests/NodeModulesDetectorTests.swift`:

```swift
import XCTest
@testable import Loft

final class NodeModulesDetectorTests: XCTestCase {
    func test_scan_findsNodeModulesAtAnyDepthWithoutRecursingIntoThem() async throws {
        let fixture = try TempDirectoryFixture()
        // Two projects, each with a node_modules. Make node_modules contain another node_modules
        // inside (transitive deps) — detector must NOT report the inner one separately.
        try fixture.writeFile("dep.js", bytes: 1_000, in: "projectA/node_modules/lodash")
        try fixture.writeFile("dep.js", bytes: 1_000, in: "projectA/node_modules/lodash/node_modules/buried")
        try fixture.writeFile("dep.js", bytes: 1_000, in: "projectB/sub/node_modules/lodash")

        let detector = NodeModulesDetector(scanRoots: [fixture.root])
        let report = await detector.scan()

        XCTAssertEqual(report.category, .nodeModules)
        XCTAssertEqual(report.items.count, 2)
        let paths = report.items.map { $0.url.path }
        XCTAssertTrue(paths.contains { $0.hasSuffix("projectA/node_modules") })
        XCTAssertTrue(paths.contains { $0.hasSuffix("projectB/sub/node_modules") })
    }

    func test_scan_missingRootsAreSkipped() async throws {
        let detector = NodeModulesDetector(scanRoots: [
            URL(fileURLWithPath: "/does/not/exist/\(UUID().uuidString)")
        ])
        let report = await detector.scan()
        XCTAssertEqual(report.items.count, 0)
    }
}
```

- [ ] **Step 2: Run, verify failure**

Expected: `cannot find 'NodeModulesDetector' in scope`.

- [ ] **Step 3: Implement `NodeModulesDetector`**

`Loft/Detectors/NodeModulesDetector.swift`:

```swift
import Foundation

struct NodeModulesDetector: CleanupDetector {
    let category: CleanupCategory = .nodeModules
    let scanRoots: [URL]

    init(scanRoots: [URL]? = nil) {
        if let scanRoots {
            self.scanRoots = scanRoots
        } else {
            let home = FileManager.default.homeDirectoryForCurrentUser
            self.scanRoots = [
                home.appendingPathComponent("Desktop"),
                home.appendingPathComponent("Documents"),
                home.appendingPathComponent("Projects")
            ].filter { FileManager.default.fileExists(atPath: $0.path) }
        }
    }

    func scan() async -> CategoryReport {
        var nodeModulesURLs: [URL] = []
        var permissionDenied = false

        for root in scanRoots {
            do {
                try findNodeModules(under: root, into: &nodeModulesURLs)
            } catch let error as NSError where error.code == NSFileReadNoPermissionError {
                permissionDenied = true
            } catch {
                // Skip individual root errors but keep going.
                continue
            }
        }

        let scanner = DiskScanner()
        var items: [CleanupItem] = []
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none

        for url in nodeModulesURLs {
            do {
                let node = try await scanner.scan(root: url, progress: nil)
                let projectName = url.deletingLastPathComponent().lastPathComponent
                let modifiedSubtitle = node.modifiedAt.map { "Last modified \(formatter.string(from: $0))" } ?? "Unknown date"
                items.append(CleanupItem(
                    url: url,
                    displayName: projectName,
                    size: node.totalSize,
                    category: category,
                    lastAccessed: node.modifiedAt,
                    subtitle: "\(url.path) — \(modifiedSubtitle)"
                ))
            } catch {
                continue
            }
        }
        items.sort { $0.size > $1.size }
        return CategoryReport(category: category, items: items, permissionDenied: permissionDenied, scanError: nil)
    }

    private func findNodeModules(under root: URL, into out: inout [URL]) throws {
        guard FileManager.default.fileExists(atPath: root.path) else { return }
        let resourceKeys: [URLResourceKey] = [.isDirectoryKey, .nameKey]
        let enumerator = FileManager.default.enumerator(
            at: root,
            includingPropertiesForKeys: resourceKeys,
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        )
        while let next = enumerator?.nextObject() as? URL {
            let values = try? next.resourceValues(forKeys: Set(resourceKeys))
            guard values?.isDirectory == true else { continue }
            if next.lastPathComponent == "node_modules" {
                out.append(next)
                enumerator?.skipDescendants()
            }
        }
    }
}
```

- [ ] **Step 4: Re-run tests, verify pass**

Expected: 2 tests pass.

---

## Task 10: `TrashService` + tests

**Files:**
- Create: `Loft/Services/TrashService.swift`
- Create: `LoftTests/TrashServiceTests.swift`

This test actually moves a temp file to the real macOS Trash, then removes it. That's the simplest way to verify the wrapper works end-to-end. Acceptable side effect — the file in Trash has a UUID name so it won't surprise anyone.

- [ ] **Step 1: Write the failing test**

`LoftTests/TrashServiceTests.swift`:

```swift
import XCTest
@testable import Loft

final class TrashServiceTests: XCTestCase {
    func test_moveToTrash_movesFileAndReportsSuccess() async throws {
        let fixture = try TempDirectoryFixture()
        let fileURL = try fixture.writeFile("loft-trash-test-\(UUID().uuidString).bin", bytes: 100)

        let item = CleanupItem(
            url: fileURL,
            displayName: fileURL.lastPathComponent,
            size: 100,
            category: .systemCaches,
            lastAccessed: nil,
            subtitle: nil
        )

        let service = TrashService()
        let outcome = await service.moveToTrash([item])

        XCTAssertEqual(outcome.succeeded.count, 1)
        XCTAssertEqual(outcome.failed.count, 0)
        XCTAssertEqual(outcome.totalBytesFreed, 100)
        XCTAssertFalse(FileManager.default.fileExists(atPath: fileURL.path), "Source file should be gone after trash")
    }

    func test_moveToTrash_missingFileReportsFailure() async throws {
        let missingURL = URL(fileURLWithPath: "/tmp/loft-does-not-exist-\(UUID().uuidString)")
        let item = CleanupItem(
            url: missingURL,
            displayName: "missing",
            size: 0,
            category: .systemCaches,
            lastAccessed: nil,
            subtitle: nil
        )

        let service = TrashService()
        let outcome = await service.moveToTrash([item])

        XCTAssertEqual(outcome.succeeded.count, 0)
        XCTAssertEqual(outcome.failed.count, 1)
    }
}
```

- [ ] **Step 2: Run, verify failure**

Expected: `cannot find 'TrashService' in scope`.

- [ ] **Step 3: Implement `TrashService`**

`Loft/Services/TrashService.swift`:

```swift
import Foundation
import AppKit

actor TrashService {
    struct Outcome: Sendable {
        let succeeded: [URL]
        let failed: [(URL, Error)]
        let totalBytesFreed: Int64
    }

    func moveToTrash(_ items: [CleanupItem]) async -> Outcome {
        var succeeded: [URL] = []
        var failed: [(URL, Error)] = []
        var bytes: Int64 = 0

        for item in items {
            let url = item.url
            do {
                try await recycleSingle(url)
                succeeded.append(url)
                bytes += item.size
            } catch {
                failed.append((url, error))
            }
        }
        return Outcome(succeeded: succeeded, failed: failed, totalBytesFreed: bytes)
    }

    private func recycleSingle(_ url: URL) async throws {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            NSWorkspace.shared.recycle([url]) { _, error in
                if let error {
                    cont.resume(throwing: error)
                } else {
                    cont.resume()
                }
            }
        }
    }
}
```

- [ ] **Step 4: Re-run tests, verify pass**

Expected: 2 tests pass. (The first test actually moves a file to the user's Trash; that's intentional. The Trash entry is harmless — UUID-named test file.)

---

## Task 11: `OperationLogger` + tests

**Files:**
- Create: `Loft/Services/OperationLogger.swift`
- Create: `LoftTests/OperationLoggerTests.swift`

- [ ] **Step 1: Write the failing test**

`LoftTests/OperationLoggerTests.swift`:

```swift
import XCTest
@testable import Loft

final class OperationLoggerTests: XCTestCase {
    func test_log_writesHeaderAndItemLines() async throws {
        let fixture = try TempDirectoryFixture()
        let logURL = fixture.root.appendingPathComponent("ops.log")
        let logger = OperationLogger(logFileURL: logURL)

        let item = CleanupItem(
            url: URL(fileURLWithPath: "/tmp/foo"),
            displayName: "foo",
            size: 1024,
            category: .systemCaches,
            lastAccessed: nil,
            subtitle: nil
        )

        await logger.logTrash(
            category: .systemCaches,
            succeeded: [item],
            failed: []
        )

        let contents = try String(contentsOf: logURL, encoding: .utf8)
        XCTAssertTrue(contents.contains("trash category=systemCaches"))
        XCTAssertTrue(contents.contains("succeeded=1"))
        XCTAssertTrue(contents.contains("bytes=1024"))
        XCTAssertTrue(contents.contains("/tmp/foo"))
    }

    func test_log_appendsRatherThanOverwrites() async throws {
        let fixture = try TempDirectoryFixture()
        let logURL = fixture.root.appendingPathComponent("ops.log")
        let logger = OperationLogger(logFileURL: logURL)

        let item = CleanupItem(
            url: URL(fileURLWithPath: "/tmp/foo"),
            displayName: "foo",
            size: 1,
            category: .systemCaches,
            lastAccessed: nil,
            subtitle: nil
        )

        await logger.logTrash(category: .systemCaches, succeeded: [item], failed: [])
        await logger.logTrash(category: .systemCaches, succeeded: [item], failed: [])

        let contents = try String(contentsOf: logURL, encoding: .utf8)
        let headerCount = contents.components(separatedBy: "trash category=").count - 1
        XCTAssertEqual(headerCount, 2)
    }
}
```

- [ ] **Step 2: Run, verify failure**

Expected: `cannot find 'OperationLogger' in scope`.

- [ ] **Step 3: Implement `OperationLogger`**

`Loft/Services/OperationLogger.swift`:

```swift
import Foundation

actor OperationLogger {
    private let logFileURL: URL
    private let isoFormatter: ISO8601DateFormatter

    init(logFileURL: URL? = nil) {
        if let logFileURL {
            self.logFileURL = logFileURL
        } else {
            let logsDir = FileManager.default
                .homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Logs/Loft")
            self.logFileURL = logsDir.appendingPathComponent("operations.log")
        }
        self.isoFormatter = ISO8601DateFormatter()
        self.isoFormatter.formatOptions = [.withInternetDateTime]
    }

    func logTrash(category: CleanupCategory, succeeded: [CleanupItem], failed: [(URL, Error)]) async {
        let timestamp = isoFormatter.string(from: Date())
        let totalBytes = succeeded.reduce(Int64(0)) { $0 + $1.size }
        var lines: [String] = []
        lines.append("\(timestamp) trash category=\(category.rawValue) succeeded=\(succeeded.count) failed=\(failed.count) bytes=\(totalBytes)")
        for item in succeeded {
            let pretty = ByteCountFormatter.string(fromByteCount: item.size, countStyle: .file)
            lines.append("  + \(item.url.path) (\(pretty))")
        }
        for (url, error) in failed {
            lines.append("  - \(url.path) (\(error.localizedDescription))")
        }
        let payload = (lines.joined(separator: "\n") + "\n").data(using: .utf8) ?? Data()
        await append(payload)
    }

    private func append(_ data: Data) async {
        let directory = logFileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        if FileManager.default.fileExists(atPath: logFileURL.path) {
            if let handle = try? FileHandle(forWritingTo: logFileURL) {
                defer { try? handle.close() }
                try? handle.seekToEnd()
                try? handle.write(contentsOf: data)
            }
        } else {
            try? data.write(to: logFileURL)
        }
    }
}
```

- [ ] **Step 4: Re-run tests, verify pass**

Expected: 2 tests pass.

---

## Task 12: `CleanupAnalyzer` + tests

**Files:**
- Create: `Loft/Services/CleanupAnalyzer.swift`
- Create: `LoftTests/CleanupAnalyzerTests.swift`

- [ ] **Step 1: Write the failing test**

`LoftTests/CleanupAnalyzerTests.swift`:

```swift
import XCTest
@testable import Loft

private struct StubDetector: CleanupDetector {
    let category: CleanupCategory
    let report: CategoryReport
    let delayNanoseconds: UInt64

    func scan() async -> CategoryReport {
        if delayNanoseconds > 0 {
            try? await Task.sleep(nanoseconds: delayNanoseconds)
        }
        return report
    }
}

final class CleanupAnalyzerTests: XCTestCase {
    func test_analyze_emitsOneReportPerDetector() async throws {
        let detectors: [any CleanupDetector] = CleanupCategory.allCases.map { category in
            StubDetector(
                category: category,
                report: CategoryReport(category: category, items: [], permissionDenied: false, scanError: nil),
                delayNanoseconds: 0
            )
        }

        let (stream, continuation) = AsyncStream<CategoryReport>.makeStream()
        async let collect: [CategoryReport] = {
            var out: [CategoryReport] = []
            for await report in stream { out.append(report) }
            return out
        }()

        let analyzer = CleanupAnalyzer(detectors: detectors)
        await analyzer.analyze(progress: continuation)
        let reports = await collect

        XCTAssertEqual(reports.count, CleanupCategory.allCases.count)
        XCTAssertEqual(Set(reports.map { $0.category }), Set(CleanupCategory.allCases))
    }
}
```

- [ ] **Step 2: Run, verify failure**

Expected: `cannot find 'CleanupAnalyzer' in scope`.

- [ ] **Step 3: Implement `CleanupAnalyzer`**

`Loft/Services/CleanupAnalyzer.swift`:

```swift
import Foundation

actor CleanupAnalyzer {
    private let detectors: [any CleanupDetector]

    init(detectors: [any CleanupDetector]? = nil) {
        if let detectors {
            self.detectors = detectors
        } else {
            self.detectors = [
                CacheDetector(),
                DerivedDataDetector(),
                OldDownloadsDetector(),
                NodeModulesDetector()
            ]
        }
    }

    func analyze(progress: AsyncStream<CategoryReport>.Continuation?) async {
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

- [ ] **Step 4: Re-run tests, verify pass**

Expected: 1 test passes.

---

## Task 13: `CleanupViewModel`

**Files:**
- Create: `Loft/ViewModels/CleanupViewModel.swift`

No unit test for the VM in V0 — its logic is mostly orchestration of services we've already tested. We exercise it via the UI smoke test in Task 19.

- [ ] **Step 1: Implement**

`Loft/ViewModels/CleanupViewModel.swift`:

```swift
import Foundation
import AppKit

@MainActor
final class CleanupViewModel: ObservableObject {
    enum State: Equatable {
        case idle
        case scanning
        case loaded
        case deleting(progress: Int, total: Int)
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var reports: [CleanupCategory: CategoryReport] = [:]
    @Published private(set) var anyPermissionDenied: Bool = false
    @Published var permissionBannerDismissed: Bool = false

    private let analyzer: CleanupAnalyzer
    private let trash: TrashService
    private let logger: OperationLogger
    private var scanTask: Task<Void, Never>?

    init(
        analyzer: CleanupAnalyzer = CleanupAnalyzer(),
        trash: TrashService = TrashService(),
        logger: OperationLogger = OperationLogger()
    ) {
        self.analyzer = analyzer
        self.trash = trash
        self.logger = logger
    }

    var totalCleanableBytes: Int64 {
        reports.values.reduce(0) { $0 + $1.totalSize }
    }

    func startScan() {
        guard scanTask == nil else { return }
        state = .scanning
        reports = [:]
        anyPermissionDenied = false

        scanTask = Task { [weak self] in
            guard let self else { return }
            let (stream, continuation) = AsyncStream<CategoryReport>.makeStream()

            let collectTask = Task { @MainActor [weak self] in
                guard let self else { return }
                for await report in stream {
                    self.reports[report.category] = report
                    if report.permissionDenied { self.anyPermissionDenied = true }
                }
            }

            await self.analyzer.analyze(progress: continuation)
            _ = await collectTask.value

            await MainActor.run {
                self.state = .loaded
                self.scanTask = nil
            }
        }
    }

    func rescanCategory(_ category: CleanupCategory) {
        let detectorOnly = CleanupAnalyzer(detectors: defaultDetector(for: category).map { [$0] } ?? [])
        Task { [weak self] in
            guard let self else { return }
            let (stream, continuation) = AsyncStream<CategoryReport>.makeStream()
            let collectTask = Task { @MainActor [weak self] in
                guard let self else { return }
                for await report in stream {
                    self.reports[report.category] = report
                }
            }
            await detectorOnly.analyze(progress: continuation)
            _ = await collectTask.value
        }
    }

    private func defaultDetector(for category: CleanupCategory) -> (any CleanupDetector)? {
        switch category {
        case .systemCaches: return CacheDetector()
        case .xcodeDerivedData: return DerivedDataDetector()
        case .oldDownloads: return OldDownloadsDetector()
        case .nodeModules: return NodeModulesDetector()
        }
    }

    func delete(items: [CleanupItem]) async {
        guard !items.isEmpty else { return }
        let category = items.first!.category
        state = .deleting(progress: 0, total: items.count)
        let outcome = await trash.moveToTrash(items)
        await logger.logTrash(category: category, succeeded: outcome.succeeded, failed: outcome.failed)
        state = .loaded
        rescanCategory(category)
    }
}
```

- [ ] **Step 2: Build to verify**

```bash
xcodegen generate && xcodebuild -project Loft.xcodeproj -scheme Loft build 2>&1 | tail -3
```

Expected: build succeeds.

---

## Task 14: `ConfirmDeleteSheet` view

**Files:**
- Create: `Loft/Views/ConfirmDeleteSheet.swift`

- [ ] **Step 1: Implement**

`Loft/Views/ConfirmDeleteSheet.swift`:

```swift
import SwiftUI

struct ConfirmDeleteSheet: View {
    let items: [CleanupItem]
    let onCancel: () -> Void
    let onConfirm: () -> Void

    private var totalSize: Int64 { items.reduce(0) { $0 + $1.size } }
    private var sampleItems: [CleanupItem] {
        Array(items.sorted { $0.size > $1.size }.prefix(5))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Move \(items.count) item\(items.count == 1 ? "" : "s") to Trash?")
                .font(.headline)
            Text("Total size: \(ByteCountFormatter.string(fromByteCount: totalSize, countStyle: .file))")
                .foregroundStyle(.secondary)

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                ForEach(sampleItems) { item in
                    HStack {
                        Text(item.displayName).lineLimit(1).truncationMode(.middle)
                        Spacer()
                        Text(ByteCountFormatter.string(fromByteCount: item.size, countStyle: .file))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    .font(.callout)
                }
                if items.count > sampleItems.count {
                    Text("…and \(items.count - sampleItems.count) more")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Divider()

            HStack {
                Button("Cancel", action: onCancel)
                Spacer()
                Button("Move to Trash", role: .destructive, action: onConfirm)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(24)
        .frame(width: 480)
    }
}
```

- [ ] **Step 2: Build**

```bash
xcodegen generate && xcodebuild -project Loft.xcodeproj -scheme Loft build 2>&1 | tail -3
```

Expected: build succeeds.

---

## Task 15: `PermissionBanner` view

**Files:**
- Create: `Loft/Views/PermissionBanner.swift`

- [ ] **Step 1: Implement**

`Loft/Views/PermissionBanner.swift`:

```swift
import SwiftUI

struct PermissionBanner: View {
    let onOpenSettings: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "lock.shield")
                .foregroundStyle(.tint)
            VStack(alignment: .leading, spacing: 2) {
                Text("Loft can find more by enabling Full Disk Access.")
                    .font(.callout.weight(.medium))
                Text("Some folders couldn't be scanned without it.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Open Settings", action: onOpenSettings)
                .buttonStyle(.bordered)
            Button(action: onDismiss) {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.separator))
    }
}
```

- [ ] **Step 2: Build**

Expected: build succeeds.

---

## Task 16: `CategoryDetailView`

**Files:**
- Create: `Loft/Views/CategoryDetailView.swift`

- [ ] **Step 1: Implement**

`Loft/Views/CategoryDetailView.swift`:

```swift
import SwiftUI

struct CategoryDetailView: View {
    let category: CleanupCategory
    @ObservedObject var vm: CleanupViewModel

    @State private var selectedIDs: Set<URL> = []
    @State private var showConfirm: Bool = false
    private static let confirmByteThreshold: Int64 = 100 * 1024 * 1024  // 100 MB
    private static let confirmItemThreshold: Int = 50

    /// Computed from vm.reports each render — so post-delete rescan refreshes the list.
    private var report: CategoryReport {
        vm.reports[category]
            ?? CategoryReport(category: category, items: [], permissionDenied: false, scanError: nil)
    }

    private var selectedItems: [CleanupItem] {
        report.items.filter { selectedIDs.contains($0.id) }
    }
    private var selectedBytes: Int64 { selectedItems.reduce(0) { $0 + $1.size } }
    private var needsConfirm: Bool {
        selectedBytes > Self.confirmByteThreshold || selectedItems.count > Self.confirmItemThreshold
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            list
            Divider()
            footer
        }
        .navigationTitle(category.displayName)
        .onAppear(perform: applyDefaultSelection)
        .sheet(isPresented: $showConfirm) {
            ConfirmDeleteSheet(
                items: selectedItems,
                onCancel: { showConfirm = false },
                onConfirm: {
                    showConfirm = false
                    Task { await performDelete() }
                }
            )
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(category.description).font(.callout).foregroundStyle(.secondary)
            Text(category.safetyNote).font(.caption).foregroundStyle(.secondary)
            HStack {
                Text("\(report.items.count) items · \(ByteCountFormatter.string(fromByteCount: report.totalSize, countStyle: .file)) total")
                    .font(.callout.weight(.medium))
                Spacer()
                Button("Select all") { selectedIDs = Set(report.items.map(\.id)) }
                    .disabled(report.items.isEmpty)
                Button("Select none") { selectedIDs.removeAll() }
                    .disabled(selectedIDs.isEmpty)
            }
        }
        .padding(16)
    }

    private var list: some View {
        List {
            ForEach(report.items) { item in
                HStack(spacing: 12) {
                    Toggle("", isOn: Binding(
                        get: { selectedIDs.contains(item.id) },
                        set: { isOn in
                            if isOn { selectedIDs.insert(item.id) }
                            else { selectedIDs.remove(item.id) }
                        }
                    ))
                    .labelsHidden()
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.displayName).font(.callout.weight(.medium))
                        if let subtitle = item.subtitle {
                            Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                        }
                    }
                    Spacer()
                    Text(ByteCountFormatter.string(fromByteCount: item.size, countStyle: .file))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 2)
            }
        }
        .listStyle(.inset)
    }

    private var footer: some View {
        HStack {
            Text(selectedItems.isEmpty
                 ? "No items selected"
                 : "\(selectedItems.count) selected · \(ByteCountFormatter.string(fromByteCount: selectedBytes, countStyle: .file))")
                .font(.callout).foregroundStyle(.secondary)
            Spacer()
            Button("Move to Trash") {
                if needsConfirm { showConfirm = true } else {
                    Task { await performDelete() }
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(selectedItems.isEmpty)
        }
        .padding(16)
    }

    private func applyDefaultSelection() {
        guard selectedIDs.isEmpty else { return }
        switch category {
        case .systemCaches, .xcodeDerivedData:
            selectedIDs = Set(report.items.map(\.id))
        case .oldDownloads, .nodeModules:
            selectedIDs = []
        }
    }

    private func performDelete() async {
        let toDelete = selectedItems
        selectedIDs.removeAll()
        await vm.delete(items: toDelete)
    }
}
```

- [ ] **Step 2: Build**

Expected: build succeeds.

---

## Task 17: `DashboardView` (with inline `CategoryCard`)

**Files:**
- Create: `Loft/Views/DashboardView.swift`

- [ ] **Step 1: Implement**

`Loft/Views/DashboardView.swift`:

```swift
import SwiftUI

struct DashboardView: View {
    @ObservedObject var vm: CleanupViewModel

    private let columns = [GridItem(.adaptive(minimum: 240), spacing: 16)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    if vm.anyPermissionDenied && !vm.permissionBannerDismissed {
                        PermissionBanner(
                            onOpenSettings: { PermissionChecker.openSystemSettings() },
                            onDismiss: { vm.permissionBannerDismissed = true }
                        )
                    }
                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(CleanupCategory.allCases) { category in
                            CategoryCard(
                                category: category,
                                report: vm.reports[category],
                                isScanning: vm.state == .scanning && vm.reports[category] == nil
                            )
                        }
                    }
                }
                .padding(20)
            }
            .navigationTitle("Loft")
            .navigationDestination(for: CleanupCategory.self) { cat in
                CategoryDetailView(category: cat, vm: vm)
            }
        }
    }

    private var header: some View {
        let totalBytes = vm.totalCleanableBytes
        let totalPretty = ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)
        return HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Reclaimable space")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Text(totalPretty)
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .monospacedDigit()
            }
            Spacer()
            switch vm.state {
            case .idle, .scanning:
                ProgressView()
            case .loaded:
                Button("Rescan") { vm.startScan() }
                    .buttonStyle(.bordered)
            case .deleting(let progress, let total):
                Text("Deleting \(progress)/\(total)…")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct CategoryCard: View {
    let category: CleanupCategory
    let report: CategoryReport?
    let isScanning: Bool

    var body: some View {
        NavigationLink(value: category) {
            cardContent
        }
        .buttonStyle(.plain)
    }

    private var cardContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: category.iconSystemName)
                    .font(.title2)
                    .foregroundStyle(.tint)
                Text(category.displayName)
                    .font(.headline)
                Spacer()
            }
            sizeRow
            Text(category.description)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.separator))
    }

    @ViewBuilder
    private var sizeRow: some View {
        if isScanning {
            HStack {
                ProgressView().controlSize(.small)
                Text("Scanning…").font(.callout).foregroundStyle(.secondary)
            }
        } else if let report {
            HStack(alignment: .firstTextBaseline) {
                Text(ByteCountFormatter.string(fromByteCount: report.totalSize, countStyle: .file))
                    .font(.title3.weight(.semibold))
                    .monospacedDigit()
                Text("· \(report.items.count) items")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        } else {
            Text("—").font(.title3).foregroundStyle(.tertiary)
        }
    }
}
```

- [ ] **Step 2: Build**

Expected: build succeeds.

---

## Task 18: Rework `ContentView` and wire up the app

**Files:**
- Modify: `Loft/ContentView.swift`

- [ ] **Step 1: Replace `ContentView`**

`Loft/ContentView.swift`:

```swift
import SwiftUI

struct ContentView: View {
    @StateObject private var vm = CleanupViewModel()

    var body: some View {
        DashboardView(vm: vm)
            .onAppear { vm.startScan() }
    }
}

#Preview { ContentView() }
```

- [ ] **Step 2: Build**

```bash
xcodegen generate && xcodebuild -project Loft.xcodeproj -scheme Loft build 2>&1 | tail -3
```

Expected: build succeeds.

---

## Task 19: Final verification — full test run + launch smoke

**Files:** none modified

- [ ] **Step 1: Run full test suite**

```bash
xcodebuild -project Loft.xcodeproj -scheme Loft test 2>&1 | grep -E "(error:|Executed|TEST)" | tail -20
```

Expected: All tests pass. Original M1 FileNodeTests (3) and PermissionCheckerTests (1) still pass. New tests:
- CleanupCategoryTests (3)
- CategoryReportTests (3)
- CacheDetectorTests (3)
- DerivedDataDetectorTests (2)
- OldDownloadsDetectorTests (2)
- NodeModulesDetectorTests (2)
- TrashServiceTests (2)
- OperationLoggerTests (2)
- CleanupAnalyzerTests (1)
- DiskScannerTests (3) — already there from M1

Expected: `TEST SUCCEEDED`.

- [ ] **Step 2: Launch the built app**

```bash
open ~/Library/Developer/Xcode/DerivedData/Loft-*/Build/Products/Debug/Loft.app
```

Expected: app window opens, dashboard appears, 4 category cards show with spinning indicators that resolve to sizes within a few seconds.

- [ ] **Step 3: Manual smoke checks**

Click a card → CategoryDetailView opens with item list. Toggle checkboxes → footer updates. Click "Move to Trash" on a small selection (<100 MB) → items disappear from list, dashboard total drops, `~/Library/Logs/Loft/operations.log` contains the entry.

- [ ] **Step 4: Report progress to the user**

Do **not** commit. Per user preference, leave changes uncommitted. Report:
- Total reclaimable size shown on dashboard
- Per-category sizes
- Path to `~/Library/Logs/Loft/operations.log` for them to review the format
- Any open questions from the spec they may want to revisit (node modules scan roots, age threshold for downloads, confirm threshold)

---

## Acceptance Criteria

(Mirrors the spec's V0 acceptance criteria — restated here for the executor.)

1. App launches → dashboard appears within ~1s with skeleton cards.
2. All 4 detectors run in parallel; each card fills in as its detector finishes.
3. Card sizes match a manual `du -sh` of the underlying paths within ~5%.
4. Clicking a card opens the detail view with the correct items.
5. Selecting items + "Move to Trash" actually moves them to the macOS Trash (verifiable in Finder Trash).
6. `~/Library/Logs/Loft/operations.log` contains one entry per delete operation in the documented format.
7. Trash operation is reversible by the user (drag from Trash back to original location).
8. Detectors that hit FDA-restricted paths fail soft + trigger the permission banner.
9. Unit tests pass: `xcodebuild test` on the `Loft` scheme.
10. No mention of the old M1 ScanView in the running app.
