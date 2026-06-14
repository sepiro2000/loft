import Foundation

/// Aggregates developer-related storage: Xcode DerivedData, simulators, package caches,
/// and node_modules folders found in common code locations.
struct DeveloperScanner: StorageScanner {
    let category: StorageCategory = .developer

    /// Where we look for node_modules. Defaults to common dev locations.
    let nodeModulesRoots: [URL]

    init(nodeModulesRoots: [URL]? = nil) {
        if let nodeModulesRoots {
            self.nodeModulesRoots = nodeModulesRoots
        } else {
            let home = FileManager.default.homeDirectoryForCurrentUser
            self.nodeModulesRoots = [
                home.appendingPathComponent("Desktop"),
                home.appendingPathComponent("Documents"),
                home.appendingPathComponent("Projects"),
                home.appendingPathComponent("Developer")
            ].filter { FileManager.default.fileExists(atPath: $0.path) }
        }
    }

    func scan() async -> StorageReport {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none

        var items: [StorageItem] = []
        var totalSize: Int64 = 0
        var totalCount: Int = 0
        var permissionDenied = false

        // 1) Xcode DerivedData — one item per project folder
        let derivedRoot = home.appendingPathComponent("Library/Developer/Xcode/DerivedData")
        if FileManager.default.fileExists(atPath: derivedRoot.path) {
            let projects = (try? FileManager.default.contentsOfDirectory(
                at: derivedRoot,
                includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey],
                options: [.skipsHiddenFiles]
            )) ?? []
            for proj in projects {
                let isDir = (try? proj.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
                guard isDir else { continue }
                let mod = (try? proj.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
                let size = ScannerHelpers.totalAllocatedSize(of: proj)
                totalSize += size
                totalCount += 1
                items.append(StorageItem(
                    url: proj,
                    displayName: stripDerivedDataHash(proj.lastPathComponent) + " · DerivedData",
                    size: size,
                    category: category,
                    isDirectory: true,
                    lastModified: mod,
                    subtitle: "Xcode build cache — \(proj.lastPathComponent)",
                    cleanupHint: .safeToDelete
                ))
            }
        }

        // 2) iOS Simulator devices (often huge)
        let simRoot = home.appendingPathComponent("Library/Developer/CoreSimulator/Devices")
        if FileManager.default.fileExists(atPath: simRoot.path) {
            let size = ScannerHelpers.totalAllocatedSize(of: simRoot)
            if size > 0 {
                totalSize += size
                totalCount += 1
                items.append(StorageItem(
                    url: simRoot,
                    displayName: "iOS Simulator devices",
                    size: size,
                    category: category,
                    isDirectory: true,
                    subtitle: "CoreSimulator devices and their installed apps",
                    cleanupHint: .userReview
                ))
            }
        }

        // 3) Common package caches + dev installations
        let cacheCandidates: [(URL, String, CleanupHint?)] = [
            (URL(fileURLWithPath: "/opt/homebrew"), "Homebrew (/opt/homebrew, Apple Silicon)", nil),
            (URL(fileURLWithPath: "/usr/local/Homebrew"), "Homebrew (/usr/local, Intel)", nil),
            (URL(fileURLWithPath: "/usr/local/Cellar"), "Homebrew formulas (/usr/local/Cellar)", nil),
            (home.appendingPathComponent(".npm"),       "npm cache",         .safeToDelete),
            (home.appendingPathComponent(".yarn/cache"), "yarn cache",        .safeToDelete),
            (home.appendingPathComponent(".pnpm-store"), "pnpm store",        .safeToDelete),
            (home.appendingPathComponent(".gradle"),    "Gradle cache",      .safeToDelete),
            (home.appendingPathComponent(".m2"),        "Maven repo (~/.m2)", .userReview),
            (home.appendingPathComponent(".cocoapods/repos"), "CocoaPods repos", .safeToDelete),
            (home.appendingPathComponent(".cargo/registry"),  "Cargo registry",  .safeToDelete),
            (home.appendingPathComponent(".rustup"),    "Rustup toolchains", .userReview),
            (home.appendingPathComponent("Library/Caches/Homebrew"), "Homebrew download cache", .safeToDelete),
            (home.appendingPathComponent("Library/Caches/CocoaPods"), "CocoaPods cache", .safeToDelete)
        ]
        for (path, label, hint) in cacheCandidates {
            guard FileManager.default.fileExists(atPath: path.path) else { continue }
            let size = ScannerHelpers.totalAllocatedSize(of: path)
            guard size > 0 else { continue }
            totalSize += size
            totalCount += 1
            items.append(StorageItem(
                url: path,
                displayName: label,
                size: size,
                category: category,
                isDirectory: true,
                subtitle: path.path,
                cleanupHint: hint
            ))
        }

        // 4) node_modules dirs
        for root in nodeModulesRoots {
            do {
                try findNodeModules(under: root) { url, modifiedAt in
                    let projectName = url.deletingLastPathComponent().lastPathComponent
                    let size = ScannerHelpers.totalAllocatedSize(of: url)
                    totalSize += size
                    totalCount += 1
                    let when = modifiedAt.map { "modified \(formatter.string(from: $0))" } ?? "unknown date"
                    items.append(StorageItem(
                        url: url,
                        displayName: "node_modules in \(projectName)",
                        size: size,
                        category: category,
                        isDirectory: true,
                        lastModified: modifiedAt,
                        subtitle: "\(url.path) — \(when)",
                        cleanupHint: .userReview
                    ))
                }
            } catch let error as NSError where error.code == NSFileReadNoPermissionError {
                permissionDenied = true
            } catch {
                continue
            }
        }

        items.sort { $0.size > $1.size }
        let topItems = Array(items.prefix(60))

        return StorageReport(
            category: category,
            topItems: topItems,
            totalSize: totalSize,
            totalItemCount: totalCount,
            permissionDenied: permissionDenied,
            scanError: nil
        )
    }

    private func stripDerivedDataHash(_ folder: String) -> String {
        if let dash = folder.lastIndex(of: "-"),
           folder.distance(from: folder.index(after: dash), to: folder.endIndex) >= 20 {
            return String(folder[..<dash])
        }
        return folder
    }

    private func findNodeModules(under root: URL, found: (URL, Date?) -> Void) throws {
        guard FileManager.default.fileExists(atPath: root.path) else { return }
        let keys: [URLResourceKey] = [.isDirectoryKey, .nameKey, .contentModificationDateKey]
        guard let enumerator = FileManager.default.enumerator(
            at: root,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else { return }
        while let next = enumerator.nextObject() as? URL {
            let values = try? next.resourceValues(forKeys: Set(keys))
            guard values?.isDirectory == true else { continue }
            if next.lastPathComponent == "node_modules" {
                found(next, values?.contentModificationDate)
                enumerator.skipDescendants()
            }
        }
    }
}
