import SwiftUI
import AppKit

/// Drills into an arbitrary directory and shows its immediate children with sizes.
/// Pushed onto the same NavigationStack as the category detail view.
struct DirectoryBrowserView: View {
    let directoryURL: URL
    let category: StorageCategory
    @ObservedObject var vm: StorageViewModel

    @State private var items: [StorageItem] = []
    @State private var totalSize: Int64 = 0
    @State private var totalCount: Int = 0
    @State private var isLoading: Bool = true
    @State private var loadError: String? = nil
    @State private var permissionDenied: Bool = false
    @State private var selectedIDs: Set<URL> = []
    @State private var showConfirm: Bool = false

    private static let confirmByteThreshold: Int64 = 100 * 1024 * 1024
    private static let confirmItemThreshold: Int = 50

    private var selectedItems: [StorageItem] {
        items.filter { selectedIDs.contains($0.id) }
    }
    private var selectedBytes: Int64 { selectedItems.reduce(0) { $0 + $1.size } }
    private var needsConfirm: Bool {
        selectedBytes > Self.confirmByteThreshold || selectedItems.count > Self.confirmItemThreshold
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            content
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if category.allowsDirectCleanup && !selectedItems.isEmpty {
                        actionBar
                    }
                }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.clear)
        .navigationTitle("")
        .task(id: directoryURL.path) {
            await load()
        }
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

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 18) {
                iconPlate
                VStack(alignment: .leading, spacing: 4) {
                    Text(directoryURL.lastPathComponent.isEmpty ? "/" : directoryURL.lastPathComponent)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(directoryURL.path)
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.textTertiary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text("In \(category.displayName)")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Theme.tintColor(for: category))
                }
                Spacer()
                summaryNumber
                revealRoot
            }
            if permissionDenied {
                permissionCallout
            }
            if !items.isEmpty {
                HStack {
                    Spacer()
                    AskAIMenu(
                        prompt: PromptBuilder.prompt(
                            forDirectory: directoryURL,
                            category: category,
                            totalSize: totalSize,
                            items: items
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
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(Theme.gradient(for: category))
                .shadow(color: Theme.tintColor(for: category).opacity(0.40), radius: 14, x: 0, y: 6)
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
            Image(systemName: "folder.fill")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Color.black.opacity(0.78))
        }
        .frame(width: 50, height: 50)
    }

    @ViewBuilder
    private var summaryNumber: some View {
        if isLoading {
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text("Computing…")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textSecondary)
            }
        } else {
            VStack(alignment: .trailing, spacing: 2) {
                Text(ByteCountFormatter.string(fromByteCount: totalSize, countStyle: .file))
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Theme.gradient(for: category))
                Text("\(totalCount) items here")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.textTertiary)
            }
        }
    }

    private var revealRoot: some View {
        Button {
            NSWorkspace.shared.activateFileViewerSelecting([directoryURL])
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "arrow.up.right.square.fill")
                    .font(.system(size: 11, weight: .semibold))
                Text("Open in Finder")
                    .font(.system(size: 11.5, weight: .semibold))
            }
            .foregroundStyle(Theme.tintColor(for: category))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                Capsule().fill(Theme.tintColor(for: category).opacity(0.12))
            )
            .overlay(
                Capsule().strokeBorder(Theme.tintColor(for: category).opacity(0.35), lineWidth: 0.7)
            )
        }
        .buttonStyle(.plain)
    }

    private var permissionCallout: some View {
        HStack(spacing: 10) {
            Image(systemName: "lock.fill")
                .font(.system(size: 12))
                .foregroundStyle(Theme.coral)
            Text("Loft can't read this folder without Full Disk Access.")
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

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        if isLoading {
            loadingState
        } else if let err = loadError {
            errorState(err)
        } else if items.isEmpty {
            emptyState
        } else {
            ScrollView {
                LazyVStack(spacing: 6) {
                    toolbar
                    ForEach(items) { item in
                        ItemRow(
                            item: item,
                            category: category,
                            isSelected: selectedIDs.contains(item.id),
                            allowsCleanup: category.allowsDirectCleanup,
                            onToggleSelect: { toggleSelect(item) }
                        )
                    }
                    if items.count >= 300 {
                        Text("Showing the top 300 items by size, out of \(totalCount).")
                            .font(.system(size: 11.5))
                            .foregroundStyle(Theme.textTertiary)
                            .padding(.top, 10)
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
            Text("\(items.count) of \(totalCount) shown")
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(Theme.textTertiary)
            Spacer()
            if category.allowsDirectCleanup {
                Button("None") { selectedIDs.removeAll() }
                    .disabled(selectedIDs.isEmpty)
            }
        }
        .controlSize(.small)
        .padding(.horizontal, 4)
        .padding(.bottom, 6)
    }

    private var loadingState: some View {
        VStack(spacing: 14) {
            Spacer()
            ProgressView()
                .controlSize(.large)
            Text("Computing sizes…")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
            Text("Large folders can take a few seconds.")
                .font(.system(size: 11.5))
                .foregroundStyle(Theme.textTertiary)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "tray")
                .font(.system(size: 36, weight: .light))
                .foregroundStyle(Theme.textTertiary)
            Text("This folder is empty")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func errorState(_ msg: String) -> some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 36, weight: .light))
                .foregroundStyle(Theme.coral)
            Text("Couldn't load this folder")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            Text(msg)
                .font(.system(size: 12))
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 36)
    }

    // MARK: - Action bar

    private var actionBar: some View {
        HStack(spacing: 18) {
            VStack(alignment: .leading, spacing: 1) {
                Text("\(selectedItems.count) selected")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text(ByteCountFormatter.string(fromByteCount: selectedBytes, countStyle: .file))
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer()
            Button {
                if needsConfirm {
                    showConfirm = true
                } else {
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
        }
        .padding(.horizontal, 36)
        .padding(.vertical, 16)
        .background(
            Rectangle()
                .fill(Theme.surfaceWarm.opacity(0.85))
                .background(.ultraThinMaterial)
                .overlay(
                    Rectangle()
                        .fill(Theme.borderWarmSubtle)
                        .frame(height: 1),
                    alignment: .top
                )
        )
    }

    // MARK: - Logic

    private func load() async {
        isLoading = true
        loadError = nil
        permissionDenied = false

        let report = await ScannerHelpers.scanDirectChildren(
            of: [directoryURL],
            category: category,
            topLimit: 300
        )

        await MainActor.run {
            items = report.topItems
            totalSize = report.totalSize
            totalCount = report.totalItemCount
            permissionDenied = report.permissionDenied
            loadError = report.scanError
            isLoading = false
        }
    }

    private func toggleSelect(_ item: StorageItem) {
        if selectedIDs.contains(item.id) {
            selectedIDs.remove(item.id)
        } else {
            selectedIDs.insert(item.id)
        }
    }

    private func performDelete() async {
        let toDelete = selectedItems
        selectedIDs.removeAll()
        await vm.delete(items: toDelete)
        await load()
    }
}
