import Foundation
import AppKit

enum PermissionChecker {
    static let systemSettingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!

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
                continue
            }
        }
        return true
    }

    static func openSystemSettings() {
        NSWorkspace.shared.open(systemSettingsURL)
    }
}
