import Foundation
import AppKit

/// Anything Loft can move to the macOS Trash. StorageItem conforms.
protocol Recyclable: Sendable {
    var url: URL { get }
    var size: Int64 { get }
}

extension StorageItem: Recyclable {}

actor TrashService {
    struct Outcome: Sendable {
        let succeeded: [URL]
        let failed: [(URL, Error)]
        let totalBytesFreed: Int64
    }

    func moveToTrash<I: Recyclable>(_ items: [I]) async -> Outcome {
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
