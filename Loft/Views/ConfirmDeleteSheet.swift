import SwiftUI

struct ConfirmDeleteSheet: View {
    let items: [StorageItem]
    let onCancel: () -> Void
    let onConfirm: () -> Void

    private var totalSize: Int64 { items.reduce(0) { $0 + $1.size } }
    private var sampleItems: [StorageItem] {
        Array(items.sorted { $0.size > $1.size }.prefix(5))
    }
    private var gradient: LinearGradient {
        if let cat = items.first?.category {
            return Theme.gradient(for: cat)
        }
        return Theme.primaryGradient
    }
    private var tint: Color {
        if let cat = items.first?.category {
            return Theme.tintColor(for: cat)
        }
        return Theme.amber
    }

    var body: some View {
        ZStack {
            Theme.backgroundGradient.ignoresSafeArea()
            Theme.glowGradient.ignoresSafeArea().blendMode(.screen)
            VStack(alignment: .leading, spacing: 20) {
                header
                Divider().overlay(Theme.borderWarmSubtle)
                itemPreview
                Divider().overlay(Theme.borderWarmSubtle)
                actions
            }
            .padding(26)
        }
        .frame(width: 520)
        .preferredColorScheme(.light)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(gradient)
                    .shadow(color: tint.opacity(0.45), radius: 14, x: 0, y: 6)
                Image(systemName: "trash")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Color.black.opacity(0.78))
            }
            .frame(width: 46, height: 46)
            VStack(alignment: .leading, spacing: 4) {
                Text("Move \(items.count) item\(items.count == 1 ? "" : "s") to Trash?")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                HStack(alignment: .lastTextBaseline, spacing: 4) {
                    Text("Frees")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                    Text(ByteCountFormatter.string(fromByteCount: totalSize, countStyle: .file))
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(gradient)
                }
            }
            Spacer()
        }
    }

    private var itemPreview: some View {
        VStack(alignment: .leading, spacing: 7) {
            ForEach(sampleItems) { item in
                HStack {
                    Circle().fill(tint.opacity(0.85)).frame(width: 5, height: 5)
                    Text(item.displayName)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    Text(ByteCountFormatter.string(fromByteCount: item.size, countStyle: .file))
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            if items.count > sampleItems.count {
                Text("…and \(items.count - sampleItems.count) more")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textTertiary)
                    .padding(.leading, 11)
                    .padding(.top, 2)
            }
        }
    }

    private var actions: some View {
        HStack(spacing: 12) {
            Button(action: onCancel) {
                Text("Cancel")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .padding(.horizontal, 20).padding(.vertical, 11)
                    .background(Capsule().fill(Theme.surfaceWarm.opacity(0.55)))
                    .overlay(Capsule().strokeBorder(Theme.borderWarmSubtle, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
            Spacer()
            Button(action: onConfirm) {
                HStack(spacing: 8) {
                    Image(systemName: "trash")
                        .font(.system(size: 13, weight: .semibold))
                    Text("Move to Trash")
                        .font(.system(size: 13, weight: .semibold))
                }
                .foregroundStyle(Color.black.opacity(0.85))
                .padding(.horizontal, 22).padding(.vertical, 11)
                .background(
                    Capsule().fill(gradient)
                        .shadow(color: tint.opacity(0.55), radius: 16, x: 0, y: 6)
                )
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.defaultAction)
        }
    }
}
