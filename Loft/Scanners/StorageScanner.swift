import Foundation

protocol StorageScanner: Sendable {
    var category: StorageCategory { get }
    func scan() async -> StorageReport
}
