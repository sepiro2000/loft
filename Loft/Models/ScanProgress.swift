import Foundation

struct ScanProgress: Equatable {
    let filesSeen: Int
    let bytesSeen: Int64
    let currentPath: String
}
