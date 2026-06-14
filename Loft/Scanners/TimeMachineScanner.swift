import Foundation

/// Reports local Time Machine snapshots that macOS keeps on the SSD.
/// Snapshot count comes from `tmutil listlocalsnapshots`; size is approximated from purgeable space.
struct TimeMachineScanner: StorageScanner {
    let category: StorageCategory = .timeMachine

    func scan() async -> StorageReport {
        let snapshots = listLocalSnapshots()
        let purgeable = purgeableBytes()

        var items: [StorageItem] = []
        if !snapshots.isEmpty {
            let formatter = DateFormatter()
            formatter.dateStyle = .medium
            formatter.timeStyle = .short
            let sortedDates = snapshots.sorted(by: >)
            let displayed = Array(sortedDates.prefix(40))
            for date in displayed {
                items.append(StorageItem(
                    url: URL(fileURLWithPath: "/Volumes/\(formatter.string(from: date))"),
                    displayName: "Snapshot · \(formatter.string(from: date))",
                    size: 0,  // per-snapshot size isn't directly available from tmutil
                    category: category,
                    isDirectory: false,
                    lastModified: date,
                    subtitle: "Auto-purged by macOS when the disk needs space."
                ))
            }
        }

        // Add one aggregate "purgeable" item that holds the size estimate.
        if purgeable > 0 {
            items.insert(StorageItem(
                url: URL(fileURLWithPath: "/Volumes/macOS-purgeable"),
                displayName: "Purgeable storage (incl. Time Machine snapshots)",
                size: purgeable,
                category: category,
                isDirectory: false,
                subtitle: "macOS frees this automatically when it needs space — Finder shows it as “available”.",
                cleanupHint: nil
            ), at: 0)
        }

        return StorageReport(
            category: category,
            topItems: items,
            totalSize: purgeable,
            totalItemCount: snapshots.count + (purgeable > 0 ? 1 : 0),
            permissionDenied: false,
            scanError: nil
        )
    }

    private func listLocalSnapshots() -> [Date] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/tmutil")
        process.arguments = ["listlocalsnapshots", "/"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()
        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            return []
        }
        guard let data = try? pipe.fileHandleForReading.readToEnd(),
              let output = String(data: data, encoding: .utf8) else {
            return []
        }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd-HHmmss"
        formatter.timeZone = TimeZone(identifier: "UTC") ?? .current
        var dates: [Date] = []
        for line in output.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            // Expected: "com.apple.TimeMachine.2026-05-31-100000.local"
            guard let range = trimmed.range(of: "com.apple.TimeMachine.") else { continue }
            let after = trimmed[range.upperBound...]
            // Strip ".local" suffix if present
            let candidate = String(after.replacingOccurrences(of: ".local", with: ""))
            if let date = formatter.date(from: candidate) {
                dates.append(date)
            }
        }
        return dates
    }

    private func purgeableBytes() -> Int64 {
        let url = URL(fileURLWithPath: "/")
        let keys: Set<URLResourceKey> = [
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey
        ]
        guard let values = try? url.resourceValues(forKeys: keys) else { return 0 }
        let important = values.volumeAvailableCapacityForImportantUsage ?? 0
        let raw = Int64(values.volumeAvailableCapacity ?? 0)
        return max(0, important - raw)
    }
}
