import SwiftUI

struct DashboardView: View {
    @ObservedObject var vm: StorageViewModel
    @State private var sortBy: SortBy = .sizeDesc

    enum SortBy: String, CaseIterable, Identifiable {
        case sizeDesc = "Size"
        case nameAsc = "Name"
        var id: String { rawValue }
    }

    private let columns = [GridItem(.adaptive(minimum: 250), spacing: 18)]

    private var sortedCategories: [StorageCategory] {
        switch sortBy {
        case .sizeDesc:
            return StorageCategory.allCases.sorted { lhs, rhs in
                let l = vm.reports[lhs]?.totalSize ?? -1
                let r = vm.reports[rhs]?.totalSize ?? -1
                if l == r { return lhs.displayName < rhs.displayName }
                return l > r
            }
        case .nameAsc:
            return StorageCategory.allCases.sorted { $0.displayName < $1.displayName }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                hero
                if vm.anyPermissionDenied && !vm.permissionBannerDismissed {
                    PermissionBanner(
                        onOpenSettings: { PermissionChecker.openSystemSettings() },
                        onDismiss: { vm.permissionBannerDismissed = true }
                    )
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
                breakdownHeader
                cards
            }
            .padding(.horizontal, 36)
            .padding(.top, 30)
            .padding(.bottom, 36)
        }
        .scrollIndicators(.automatic)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.clear)
        .toolbar(.hidden, for: .windowToolbar)
    }

    private var breakdownHeader: some View {
        HStack(alignment: .firstTextBaseline) {
            sectionLabel("STORAGE BREAKDOWN")
            Spacer()
            sortPicker
        }
    }

    private var sortPicker: some View {
        HStack(spacing: 8) {
            Text("Sort by")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Theme.textTertiary)
            Picker("", selection: $sortBy) {
                ForEach(SortBy.allCases) { option in
                    Text(option.rawValue).tag(option)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 140)
        }
    }

    // MARK: - Hero

    @ViewBuilder
    private var hero: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("YOUR DISK")
                        .font(Theme.sectionLabelFont())
                        .tracking(2.2)
                        .foregroundStyle(Theme.textTertiary)
                    Text(volumeName)
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                }
                Spacer()
                rescanButton
            }
            if let capacity = vm.capacity {
                CapacityBar(capacity: capacity, reports: vm.reports)
            } else {
                scanningSkeleton
            }
        }
        .padding(24)
        .cardChrome(cornerRadius: 22)
    }

    private var volumeName: String {
        if let url = vm.capacity?.volumeURL,
           let values = try? url.resourceValues(forKeys: [.volumeNameKey]),
           let name = values.volumeName {
            return name
        }
        return "Macintosh HD"
    }

    @ViewBuilder
    private var rescanButton: some View {
        switch vm.state {
        case .scanning:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(scanningSubtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
            }
            .padding(.horizontal, 14).padding(.vertical, 9)
            .background(Capsule().fill(Theme.surfaceWarm.opacity(0.55)))
            .overlay(Capsule().strokeBorder(Theme.borderWarmSubtle, lineWidth: 1))
        case .deleting(let p, let t):
            Text("Deleting \(p)/\(t)…")
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .foregroundStyle(Theme.textSecondary)
                .padding(.horizontal, 14).padding(.vertical, 9)
                .background(Capsule().fill(Theme.surfaceWarm.opacity(0.55)))
        default:
            Button { vm.startScan() } label: {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 12, weight: .semibold))
                    Text("Rescan")
                        .font(.system(size: 12, weight: .semibold))
                }
                .foregroundStyle(Color.black.opacity(0.85))
                .padding(.horizontal, 16).padding(.vertical, 9)
                .background(
                    Capsule().fill(Theme.primaryGradient)
                        .shadow(color: Theme.amber.opacity(0.5), radius: 14, x: 0, y: 5)
                )
            }
            .buttonStyle(.plain)
        }
    }

    private var scanningSubtitle: String {
        switch vm.state {
        case .scanning:
            let done = vm.reports.count
            return "Scanning · \(done)/\(StorageCategory.allCases.count)"
        default:
            return ""
        }
    }

    private var scanningSkeleton: some View {
        VStack(alignment: .leading, spacing: 12) {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Theme.surfaceWarm.opacity(0.3))
                .frame(width: 280, height: 22)
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Theme.surfaceWarm.opacity(0.3))
                .frame(height: 30)
        }
        .redacted(reason: .placeholder)
    }

    // MARK: - Section label

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(Theme.sectionLabelFont())
            .tracking(2.2)
            .foregroundStyle(Theme.textTertiary)
    }

    // MARK: - Cards

    private var cards: some View {
        LazyVGrid(columns: columns, spacing: 18) {
            ForEach(Array(sortedCategories.enumerated()), id: \.element) { index, category in
                CategoryCard(
                    category: category,
                    report: vm.reports[category],
                    capacity: vm.capacity,
                    isScanning: vm.state == .scanning && vm.reports[category] == nil
                )
                .transition(.opacity.combined(with: .offset(y: 12)))
                .animation(.spring(response: 0.55, dampingFraction: 0.85).delay(Double(index) * 0.04), value: vm.reports[category] != nil)
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: sortBy)
    }
}

// MARK: - Category card

private struct CategoryCard: View {
    let category: StorageCategory
    let report: StorageReport?
    let capacity: DiskCapacity?
    let isScanning: Bool

    @State private var isHovered = false

    var body: some View {
        NavigationLink(value: category) {
            cardBody
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .scaleEffect(isHovered ? 1.015 : 1.0)
        .animation(.spring(response: 0.32, dampingFraction: 0.78), value: isHovered)
    }

    private var cardBody: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            sizeBlock
            footer
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 178, alignment: .topLeading)
        .cardChrome(cornerRadius: 18)
        .overlay(alignment: .topTrailing) {
            if report?.permissionDenied == true {
                Image(systemName: "lock.fill")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.textTertiary)
                    .padding(8)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            iconPlate
            VStack(alignment: .leading, spacing: 3) {
                Text(category.displayName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text(category.shortDescription)
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }

    private var iconPlate: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.gradient(for: category))
                .shadow(color: Theme.tintColor(for: category).opacity(0.45), radius: 13, x: 0, y: 5)
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
            Image(systemName: category.iconSystemName)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Color.black.opacity(0.78))
        }
        .frame(width: 42, height: 42)
    }

    @ViewBuilder
    private var sizeBlock: some View {
        if isScanning {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Scanning…")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
            }
            .padding(.vertical, 4)
        } else if let report {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .lastTextBaseline, spacing: 5) {
                    Text(splitValue(report.totalSize))
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Theme.gradient(for: category))
                    Text(splitUnit(report.totalSize))
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.tintColor(for: category).opacity(0.9))
                }
                if let capacity = capacity, capacity.totalBytes > 0 {
                    let pct = Double(report.totalSize) / Double(capacity.totalBytes) * 100
                    Text(pctLabel(pct))
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(Theme.textTertiary)
                }
            }
        } else {
            Text("—")
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.textTertiary)
        }
    }

    private var footer: some View {
        HStack {
            if let report, !isScanning {
                Text("\(report.totalItemCount) item\(report.totalItemCount == 1 ? "" : "s")")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.textTertiary)
            } else {
                Text(" ")
            }
            Spacer()
            HStack(spacing: 4) {
                Text("Inspect")
                    .font(.system(size: 11, weight: .semibold))
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
            }
            .foregroundStyle(Theme.tintColor(for: category))
            .opacity(isHovered ? 1.0 : 0.75)
        }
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
    private func pctLabel(_ pct: Double) -> String {
        if pct >= 1 { return String(format: "%.1f%% of disk", pct) }
        if pct >= 0.1 { return String(format: "%.2f%% of disk", pct) }
        return "<0.1% of disk"
    }
}
