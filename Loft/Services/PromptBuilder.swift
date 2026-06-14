import Foundation

/// Generates structured prompts an LLM can answer about a specific storage item, category, or directory.
enum PromptBuilder {
    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .none
        return f
    }()

    // MARK: - Per-item

    static func prompt(for item: StorageItem, in category: StorageCategory) -> String {
        var lines: [String] = []
        lines.append("I'm reviewing disk usage on my Mac and need advice about a specific item I found.")
        lines.append("")
        lines.append("**Item:**")
        lines.append("- Name: `\(item.displayName)`")
        lines.append("- Path: `\(item.url.path)`")
        lines.append("- Size: \(ByteCountFormatter.string(fromByteCount: item.size, countStyle: .file))")
        lines.append("- Kind: \(item.isDirectory ? "Directory" : "File")")
        if let modified = item.lastModified {
            lines.append("- Last modified: \(dateFormatter.string(from: modified))")
        }
        if let accessed = item.lastAccessed {
            lines.append("- Last accessed: \(dateFormatter.string(from: accessed))")
        }
        lines.append("- macOS Settings category: **\(category.displayName)**")
        if let hint = item.cleanupHint {
            lines.append("- A disk-cleanup utility (Loft) tagged it: \(hint.label)")
        }
        lines.append("")
        lines.append("**Please tell me:**")
        lines.append("1. What is this in plain language? What stores it, why is it there?")
        lines.append("2. Is it safe to delete? What breaks or what data is lost?")
        lines.append("3. If I should remove it, what's the recommended way — an in-app setting, a built-in uninstaller, a Terminal command (please give the exact command), Finder steps, or something else?")
        lines.append("4. If I shouldn't delete it directly, is there a way to reduce its size or otherwise manage it cleanly?")
        return lines.joined(separator: "\n")
    }

    // MARK: - Per-category

    static func prompt(forCategory category: StorageCategory, totalSize: Int64, items: [StorageItem]) -> String {
        var lines: [String] = []
        lines.append("I'm reviewing macOS disk usage in the **\(category.displayName)** category and want help understanding it.")
        lines.append("")
        lines.append("**Category total:** \(ByteCountFormatter.string(fromByteCount: totalSize, countStyle: .file))")
        if let note = category.explainNote {
            lines.append("**Category context:** \(note)")
        }
        lines.append("")
        lines.append("**Top items / sources Loft found:**")
        for it in items.prefix(20) {
            let kind = it.isDirectory ? "(dir)" : "(file)"
            lines.append("- `\(it.url.path)` \(kind) — \(ByteCountFormatter.string(fromByteCount: it.size, countStyle: .file))")
        }
        if items.count > 20 {
            lines.append("- …and \(items.count - 20) more")
        }
        lines.append("")
        lines.append("**Please tell me:**")
        lines.append("1. What does each of these actually store, grouped if it's clearer?")
        lines.append("2. Which are safe to clean and which I should leave alone?")
        lines.append("3. For the safe-to-clean ones, what's the right way to clean each — specific Terminal commands, Finder steps, app settings?")
        lines.append("4. Are any of these signs of a bigger issue (e.g. a runaway log, broken cache) I should look into?")
        return lines.joined(separator: "\n")
    }

    // MARK: - Per-directory (drill-down view)

    static func prompt(forDirectory url: URL, category: StorageCategory, totalSize: Int64, items: [StorageItem]) -> String {
        var lines: [String] = []
        lines.append("I'm exploring the folder `\(url.path)` on my Mac (it sits under the **\(category.displayName)** category) and want help understanding it.")
        lines.append("")
        lines.append("**Folder total:** \(ByteCountFormatter.string(fromByteCount: totalSize, countStyle: .file)) across \(items.count) immediate items.")
        lines.append("")
        lines.append("**Largest items inside:**")
        for it in items.prefix(15) {
            let kind = it.isDirectory ? "(dir)" : "(file)"
            lines.append("- `\(it.displayName)` \(kind) — \(ByteCountFormatter.string(fromByteCount: it.size, countStyle: .file))")
        }
        if items.count > 15 {
            lines.append("- …and \(items.count - 15) more")
        }
        lines.append("")
        lines.append("**Please tell me:**")
        lines.append("1. What is this folder for, in plain language?")
        lines.append("2. For the largest items: what are they, and is each safe to remove?")
        lines.append("3. What's the recommended cleanup approach — Terminal commands, Finder steps, in-app settings, or none?")
        return lines.joined(separator: "\n")
    }
}
