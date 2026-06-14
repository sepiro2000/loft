import SwiftUI
import AppKit

/// Single row in the storage item list — used by both CategoryDetailView and DirectoryBrowserView.
/// Directories get a trailing NavigationLink chevron that pushes a `DirectoryBrowserView`.
struct ItemRow: View {
    let item: StorageItem
    let category: StorageCategory
    let isSelected: Bool
    let allowsCleanup: Bool
    let onToggleSelect: () -> Void

    @State private var isHovered = false

    private var tint: Color { Theme.tintColor(for: category) }
    private var gradient: LinearGradient { Theme.gradient(for: category) }

    private var canReveal: Bool {
        item.url.scheme == "file" && FileManager.default.fileExists(atPath: item.url.path)
    }

    private var isDrillable: Bool {
        item.isDirectory && canReveal
    }

    var body: some View {
        HStack(spacing: 12) {
            if allowsCleanup {
                checkbox
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(item.displayName)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    if let hint = item.cleanupHint {
                        cleanupBadge(hint)
                    }
                }
                if let subtitle = item.subtitle {
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.textTertiary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            Spacer(minLength: 12)
            Text(ByteCountFormatter.string(fromByteCount: item.size, countStyle: .file))
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(isSelected ? tint : Theme.textSecondary)
            if canReveal {
                revealButton
            }
            AskAIMenu(
                prompt: PromptBuilder.prompt(for: item, in: category),
                tint: tint,
                style: .icon
            )
            if isDrillable {
                drillButton
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, 14)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(rowBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(rowBorder, lineWidth: 1)
        )
        .onHover { isHovered = $0 }
        .animation(.easeOut(duration: 0.18), value: isHovered)
        .animation(.easeOut(duration: 0.18), value: isSelected)
        .contextMenu {
            if canReveal {
                Button("Reveal in Finder") {
                    NSWorkspace.shared.activateFileViewerSelecting([item.url])
                }
                Button("Copy Path") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(item.url.path, forType: .string)
                }
            }
        }
    }

    private var revealButton: some View {
        Button {
            NSWorkspace.shared.activateFileViewerSelecting([item.url])
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "arrow.up.right.square.fill")
                    .font(.system(size: 11, weight: .semibold))
                Text("Reveal")
                    .font(.system(size: 11.5, weight: .semibold))
            }
            .foregroundStyle(tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                Capsule().fill(tint.opacity(isHovered ? 0.18 : 0.10))
            )
            .overlay(
                Capsule().strokeBorder(tint.opacity(0.35), lineWidth: 0.7)
            )
        }
        .buttonStyle(.plain)
        .help("Reveal in Finder")
    }

    private var drillButton: some View {
        NavigationLink(value: DirectoryDestination(url: item.url, category: category)) {
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 26, height: 26)
                .background(
                    Circle().fill(tint.opacity(isHovered ? 0.18 : 0.10))
                )
                .overlay(
                    Circle().strokeBorder(tint.opacity(0.35), lineWidth: 0.7)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Drill into this folder")
    }

    private var checkbox: some View {
        Button(action: onToggleSelect) {
            ZStack {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isSelected ? AnyShapeStyle(gradient) : AnyShapeStyle(Theme.surfaceWarmHi.opacity(0.5)))
                    .frame(width: 19, height: 19)
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(isSelected ? tint.opacity(0.55) : Theme.borderWarmSubtle, lineWidth: 1)
                    .frame(width: 19, height: 19)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(Color.black.opacity(0.85))
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func cleanupBadge(_ hint: CleanupHint) -> some View {
        let color: Color = hint == .safeToDelete ? Theme.amber : Theme.coral
        return Text(hint.label)
            .font(.system(size: 9.5, weight: .semibold))
            .tracking(0.4)
            .foregroundStyle(color)
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(Capsule().fill(color.opacity(0.12)))
            .overlay(Capsule().strokeBorder(color.opacity(0.35), lineWidth: 0.5))
    }

    private var rowBackground: Color {
        if isSelected { return tint.opacity(0.10) }
        if isHovered { return Theme.surfaceWarm.opacity(0.35) }
        return Theme.surfaceWarm.opacity(0.16)
    }

    private var rowBorder: Color {
        if isSelected { return tint.opacity(0.45) }
        return Theme.borderWarmSubtle.opacity(isHovered ? 0.6 : 0.30)
    }
}
