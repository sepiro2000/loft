import Foundation

/// Reads volume capacity using the same keys macOS Settings → Storage uses.
enum DiskCapacityProbe {
    static func probeRootVolume() -> DiskCapacity? {
        probe(volumeURL: URL(fileURLWithPath: "/"))
    }

    static func probe(volumeURL: URL) -> DiskCapacity? {
        let keys: Set<URLResourceKey> = [
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey
        ]
        guard let values = try? volumeURL.resourceValues(forKeys: keys),
              let total = values.volumeTotalCapacity else {
            return nil
        }
        // Prefer the "important usage" available (matches Settings → Storage), fall back to plain available.
        let available: Int64
        if let important = values.volumeAvailableCapacityForImportantUsage {
            available = important
        } else if let plain = values.volumeAvailableCapacity {
            available = Int64(plain)
        } else {
            available = 0
        }
        let used = max(0, Int64(total) - available)
        return DiskCapacity(
            totalBytes: Int64(total),
            availableBytes: available,
            usedBytes: used,
            volumeURL: volumeURL
        )
    }
}
