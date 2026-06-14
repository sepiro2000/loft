import Foundation

/// Volume capacity numbers, mirroring what macOS Settings → Storage shows.
struct DiskCapacity: Sendable, Equatable {
    let totalBytes: Int64
    let availableBytes: Int64   // includes purgeable, matches Apple's "available" number
    let usedBytes: Int64
    let volumeURL: URL

    var usedFraction: Double {
        guard totalBytes > 0 else { return 0 }
        return Double(usedBytes) / Double(totalBytes)
    }

    static let zero = DiskCapacity(
        totalBytes: 0,
        availableBytes: 0,
        usedBytes: 0,
        volumeURL: URL(fileURLWithPath: "/")
    )
}
