import SwiftUI

struct CategoryDetailView: View {
    let category: StorageCategory
    @ObservedObject var vm: StorageViewModel

    @State private var selectedIDs: Set<URL> = []
    @State private var showConfirm: Bool = false
    private static let confirmByteThreshold: Int64 = 100 * 1024 * 1024
    private static let confirmItemThreshold: Int = 50

    private var report: StorageReport {
        vm.reports[category] ?? .empty(category)
    }

    private var visibleItems: [StorageItem] { report.topItems }

    private var selectedItems: [StorageItem] {
        visibleItems.filter { selectedIDs.contains($0.id) }
    }
    private var selectedBytes: Int64 { selectedItems.reduce(0) { $0 + $1.size } }
    private var needsConfirm: Bool {
        selectedBytes > Self.confirmByteThreshold || selectedItems.count > Self.confirmItemThreshold
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            itemList
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if category.allowsDirectCleanup && (!selectedItems.isEmpty || hasAnyCleanupHint) {
                        actionBar
                    }
                }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.clear)
        .navigationTitle("")
        .sheet(isPresented: $showConfirm) {
            ConfirmDeleteSheet(
                items: selectedItems,
                onCancel: { showConfirm = false },
                onConfirm: {
                    showConfirm = false
                    Task { await performDelete() }
                }
            )
        }
    }

    private var hasAnyCleanupHint: Bool {
        visibleItems.contains { $0.cleanupHint != nil }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 18) {
                iconPlate
                VStack(alignment: .leading, spacing: 4) {
                    Text(category.displayName)
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(Theme.textPrimary)
                    Text(category.shortDescription)
                        .font(.system(size: 12.5))
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                summaryNumber
            }
            if let note = category.explainNote {
                explainCallout(text: note)
            }
            if let hint = category.revealHint {
                revealHintCallout(text: hint)
            }
            if report.permissionDenied {
                permissionCallout
            }
            if !visibleItems.isEmpty {
                HStack {
                    Spacer()
                    AskAIMenu(
                        prompt: PromptBuilder.prompt(
                            forCategory: category,
                            totalSize: report.totalSize,
                            items: visibleItems
                        ),
                        tint: Theme.tintColor(for: category),
                        style: .pill
                    )
                }
            }
        }
        .padding(.horizontal, 36)
        .padding(.top, 24)
        .padding(.bottom, 18)
    }

    private var iconPlate: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(Theme.gradient(for: category))
                .shadow(color: Theme.tintColor(for: category).opacity(0.45), radius: 16, x: 0, y: 8)
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
            Image(systemName: category.iconSystemName)
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(Color.black.opacity(0.78))
        }
        .frame(width: 60, height: 60)
    }

    @ViewBuilder
    private var summaryNumber: some View {
        VStack(alignment: .trailing, spacing: 2) {
            HStack(alignment: .lastTextBaseline, spacing: 5) {
                Text(splitValue(report.totalSize))
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Theme.gradient(for: category))
                Text(splitUnit(report.totalSize))
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.tintColor(for: category).opacity(0.9))
            }
            Text("\(report.totalItemCount) items total")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Theme.textTertiary)
        }
    }

    private func explainCallout(text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "lightbulb.fill")
                .font(.system(size: 12))
                .foregroundStyle(Theme.amber.opacity(0.9))
            Text(text)
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Theme.amber.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(Theme.amber.opacity(0.20), lineWidth: 1)
        )
    }

    private func revealHintCallout(text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "arrow.up.right.square.fill")
                .font(.system(size: 12))
                .foregroundStyle(Theme.tintColor(for: category))
            Text(text)
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Theme.tintColor(for: category).opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(Theme.tintColor(for: category).opacity(0.20), lineWidth: 1)
        )
    }

    private var permissionCallout: some View {
        HStack(spacing: 10) {
            Image(systemName: "lock.fill")
                .font(.system(size: 12))
                .foregroundStyle(Theme.coral)
            Text("Some files in this category need Full Disk Access to read.")
                .font(.system(size: 12))
                .foregroundStyle(Theme.textSecondary)
            Spacer()
            Button("Grant") { PermissionChecker.openSystemSettings() }
                .controlSize(.small)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Theme.coral.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(Theme.coral.opacity(0.20), lineWidth: 1)
        )
    }

    // MARK: - List

    @ViewBuilder
    private var itemList: some View {
        if visibleItems.isEmpty && !category.likelyContributors.isEmpty {
            likelyContributorsView
        } else if visibleItems.isEmpty && !report.permissionDenied {
            emptyState
        } else {
            ScrollView {
                LazyVStack(spacing: 6) {
                    if !visibleItems.isEmpty {
                        toolbar
                    }
                    ForEach(visibleItems) { item in
                        ItemRow(
                            item: item,
                            category: category,
                            isSelected: selectedIDs.contains(item.id),
                            allowsCleanup: category.allowsDirectCleanup,
                            onToggleSelect: { toggleSelect(item) }
                        )
                    }
                    if report.totalItemCount > visibleItems.count {
                        Text("…and \(report.totalItemCount - visibleItems.count) more, hidden for brevity.")
                            .font(.system(size: 11.5))
                            .foregroundStyle(Theme.textTertiary)
                            .padding(.top, 8)
                    }
                }
                .padding(.horizontal, 36)
                .padding(.top, 4)
                .padding(.bottom, 36)
            }
            .scrollIndicators(.automatic)
        }
    }

    private var toolbar: some View {
        HStack {
            if category.allowsDirectCleanup {
                Text(selectedItems.isEmpty
                     ? "\(visibleItems.count) items"
                     : "\(selectedItems.count) of \(visibleItems.count) selected")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.textTertiary)
            } else {
                Text("\(visibleItems.count) items · read-only here")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.textTertiary)
            }
            Spacer()
            if category.allowsDirectCleanup {
                Button("Select safe-to-clean") { selectSafeToClean() }
                    .disabled(!visibleItems.contains { $0.cleanupHint == .safeToDelete })
                Button("None") { selectedIDs.removeAll() }
                    .disabled(selectedIDs.isEmpty)
            }
        }
        .controlSize(.small)
        .padding(.horizontal, 4)
        .padding(.bottom, 6)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Spacer(minLength: 0)
            Image(systemName: "tray")
                .font(.system(size: 36, weight: .light))
                .foregroundStyle(Theme.textTertiary)
            Text("Nothing in this category")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            Text("Loft didn't find any items at the scanned paths.")
                .font(.system(size: 12))
                .foregroundStyle(Theme.textSecondary)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var likelyContributorsView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Spacer().frame(height: 4)
                Text("LIKELY CONTRIBUTORS")
                    .font(Theme.sectionLabelFont())
                    .tracking(2.2)
                    .foregroundStyle(Theme.textTertiary)
                    .padding(.bottom, 2)

                ForEach(Array(category.likelyContributors.enumerated()), id: \.offset) { _, item in
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 10) {
                            Image(systemName: "circle.fill")
                                .font(.system(size: 5))
                                .foregroundStyle(Theme.tintColor(for: category))
                            Text(item.title)
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(Theme.textPrimary)
                        }
                        Text(item.detail)
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.leading, 19)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(Theme.surfaceWarm)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .strokeBorder(Theme.borderWarmSubtle, lineWidth: 1)
                    )
                }

                Text("Loft surfaces these because they typically account for the bulk of disk space outside the categories above. Nothing here is directly actionable from inside Loft.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Theme.textTertiary)
                    .padding(.top, 6)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 36)
            .padding(.bottom, 36)
        }
        .scrollIndicators(.automatic)
    }

    // MARK: - Action bar

    private var actionBar: some View {
        HStack(spacing: 18) {
            VStack(alignment: .leading, spacing: 1) {
                Text(selectedItems.isEmpty ? "Select items to clean" : "\(selectedItems.count) selected")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                if !selectedItems.isEmpty {
                    Text(ByteCountFormatter.string(fromByteCount: selectedBytes, countStyle: .file))
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            Spacer()
            Button {
                if needsConfirm { showConfirm = true } else {
                    Task { await performDelete() }
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "trash")
                        .font(.system(size: 13, weight: .semibold))
                    Text("Move to Trash")
                        .font(.system(size: 13, weight: .semibold))
                }
                .foregroundStyle(Color.black.opacity(0.85))
                .padding(.horizontal, 18).padding(.vertical, 11)
                .background(
                    Capsule()
                        .fill(Theme.gradient(for: category))
                        .shadow(color: Theme.tintColor(for: category).opacity(0.5), radius: 16, x: 0, y: 6)
                )
            }
            .buttonStyle(.plain)
            .disabled(selectedItems.isEmpty)
            .opacity(selectedItems.isEmpty ? 0.55 : 1.0)
        }
        .padding(.horizontal, 36)
        .padding(.vertical, 16)
        .background(
            Rectangle()
                .fill(Theme.backgroundDeep.opacity(0.7))
                .background(.ultraThinMaterial)
                .overlay(
                    Rectangle()
                        .fill(Theme.borderWarmSubtle)
                        .frame(height: 1),
                    alignment: .top
                )
        )
    }

    // MARK: - Logic helpers

    private func toggleSelect(_ item: StorageItem) {
        if selectedIDs.contains(item.id) {
            selectedIDs.remove(item.id)
        } else {
            selectedIDs.insert(item.id)
        }
    }

    private func selectSafeToClean() {
        let safe = visibleItems.filter { $0.cleanupHint == .safeToDelete }
        selectedIDs.formUnion(safe.map(\.id))
    }

    private func performDelete() async {
        let toDelete = selectedItems
        selectedIDs.removeAll()
        await vm.delete(items: toDelete)
    }

    private func splitValue(_ bytes: Int64) -> String {
        let s = ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
        return s.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true).first.map(String.init) ?? s
    }
    private func splitUnit(_ bytes: Int64) -> String {
        let s = ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
        let parts = s.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
        return parts.count > 1 ? String(parts[1]) : ""
    }
}

