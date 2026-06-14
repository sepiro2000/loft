import SwiftUI

/// Macintosh-style horizontal segmented capacity bar with cursor-anchored tooltip.
struct CapacityBar: View {
    let capacity: DiskCapacity
    let reports: [StorageCategory: StorageReport]

    private let barHeight: CGFloat = 32
    private let cornerRadius: CGFloat = 8

    fileprivate struct Segment: Identifiable {
        let id: String
        let label: String
        let bytes: Int64
        let color: Color
        let gradient: LinearGradient?
        let percent: Double
        let explainer: String?
    }

    @State private var hoverLocation: CGPoint? = nil
    @State private var hoveredSegmentID: String? = nil

    private var segments: [Segment] {
        var out: [Segment] = []
        let totalDenom = max(1, capacity.totalBytes)
        // Categories sorted by size desc (largest first).
        let active = StorageCategory.allCases
            .compactMap { cat -> (StorageCategory, StorageReport)? in
                guard let r = reports[cat], r.totalSize > 0 else { return nil }
                return (cat, r)
            }
            .sorted { $0.1.totalSize > $1.1.totalSize }
        for (category, report) in active {
            let explainer: String?
            if category == .other {
                explainer = category.shortDescription
            } else {
                explainer = nil
            }
            out.append(Segment(
                id: category.rawValue,
                label: category.displayName,
                bytes: report.totalSize,
                color: Theme.tintColor(for: category),
                gradient: Theme.gradient(for: category),
                percent: Double(report.totalSize) / Double(totalDenom) * 100,
                explainer: explainer
            ))
        }
        // Free space tail
        out.append(Segment(
            id: "_available",
            label: "Available",
            bytes: capacity.availableBytes,
            color: Theme.surfaceWarmHi,
            gradient: nil,
            percent: Double(capacity.availableBytes) / Double(totalDenom) * 100,
            explainer: "Free disk space."
        ))
        return out
    }

    private var hoveredSegment: Segment? {
        guard let id = hoveredSegmentID else { return nil }
        return segments.first { $0.id == id }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            barTop
            bar
            legend
        }
    }

    // MARK: - Top stats

    private var barTop: some View {
        HStack(alignment: .lastTextBaseline) {
            HStack(alignment: .lastTextBaseline, spacing: 6) {
                Text(formatNumber(capacity.usedBytes))
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Theme.primaryGradient)
                Text(formatUnit(capacity.usedBytes))
                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.verdant)
                Text("used of")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.leading, 4)
                Text(ByteCountFormatter.string(fromByteCount: capacity.totalBytes, countStyle: .file))
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
            }
            Spacer()
            HStack(spacing: 6) {
                Circle().fill(Theme.textSecondary.opacity(0.4)).frame(width: 6, height: 6)
                Text("\(ByteCountFormatter.string(fromByteCount: capacity.availableBytes, countStyle: .file)) available")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
            }
        }
    }

    // MARK: - Bar with floating tooltip

    private var bar: some View {
        GeometryReader { geo in
            let totalWidth = geo.size.width
            HStack(spacing: 0) {
                ForEach(segments) { seg in
                    let w = max(0, totalWidth * CGFloat(seg.bytes) / CGFloat(max(1, capacity.totalBytes)))
                    segmentView(seg, width: w)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Theme.borderWarm.opacity(0.5), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.06), radius: 10, x: 0, y: 4)
            .onContinuousHover { phase in
                switch phase {
                case .active(let loc):
                    hoverLocation = loc
                    hoveredSegmentID = findSegment(at: loc.x, totalWidth: totalWidth)
                case .ended:
                    hoverLocation = nil
                    hoveredSegmentID = nil
                }
            }
            .overlay(alignment: .topLeading) {
                // Tooltip rendered via .overlay so its size does NOT affect the bar's layout.
                if let loc = hoverLocation, let seg = hoveredSegment {
                    tooltipView(for: seg)
                        .fixedSize()
                        .offset(positionedOffset(cursor: loc, viewWidth: totalWidth, barHeight: barHeight))
                        .allowsHitTesting(false)
                        .transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.12), value: hoveredSegmentID)
        }
        .frame(height: barHeight)
    }

    @ViewBuilder
    private func segmentView(_ seg: Segment, width: CGFloat) -> some View {
        let isHovered = hoveredSegmentID == seg.id
        ZStack {
            if let gradient = seg.gradient {
                Rectangle().fill(gradient)
            } else {
                Rectangle().fill(seg.color.opacity(seg.id == "_available" ? 0.7 : 0.5))
            }
            if isHovered {
                Rectangle()
                    .fill(Color.white.opacity(0.22))
            }
        }
        .frame(width: width)
    }

    // MARK: - Tooltip view

    private func tooltipView(for seg: Segment) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Circle().fill(seg.color).frame(width: 8, height: 8)
                Text(seg.label)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Spacer(minLength: 8)
            }
            HStack(alignment: .lastTextBaseline, spacing: 6) {
                Text(ByteCountFormatter.string(fromByteCount: seg.bytes, countStyle: .file))
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Theme.textPrimary)
                Text(formatPercent(seg.percent))
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Theme.verdant)
            }
            if let explainer = seg.explainer {
                Text(explainer)
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 240, alignment: .leading)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Theme.borderWarm.opacity(0.7), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.18), radius: 16, x: 0, y: 6)
    }

    private func positionedOffset(cursor: CGPoint, viewWidth: CGFloat, barHeight: CGFloat) -> CGSize {
        // Tooltip width estimate — fixed-size lets us approximate.
        let approxWidth: CGFloat = 280
        let preferredX = cursor.x + 14
        let maxX = max(0, viewWidth - approxWidth)
        let clampedX = max(0, min(preferredX, maxX))
        // Always position above the bar (y < 0 relative to bar top).
        let y: CGFloat = -110
        return CGSize(width: clampedX, height: y)
    }

    private func findSegment(at x: CGFloat, totalWidth: CGFloat) -> String? {
        guard totalWidth > 0 else { return nil }
        let totalBytes = max(1, capacity.totalBytes)
        var cursor: CGFloat = 0
        for seg in segments {
            let w = totalWidth * CGFloat(seg.bytes) / CGFloat(totalBytes)
            if x < cursor + w {
                return seg.id
            }
            cursor += w
        }
        return segments.last?.id
    }

    // MARK: - Legend

    private var legend: some View {
        LazyVGrid(columns: [
            GridItem(.adaptive(minimum: 200), spacing: 16)
        ], alignment: .leading, spacing: 8) {
            ForEach(segments.filter { $0.id != "_available" }) { seg in
                HStack(spacing: 8) {
                    Circle().fill(seg.color).frame(width: 8, height: 8)
                    Text(seg.label)
                        .font(.system(size: 11.5))
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(formatPercent(seg.percent))
                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Theme.textTertiary)
                    Text(ByteCountFormatter.string(fromByteCount: seg.bytes, countStyle: .file))
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Theme.textPrimary)
                        .frame(minWidth: 60, alignment: .trailing)
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(hoveredSegmentID == seg.id ? Theme.surfaceWarm : Color.clear)
                )
                .onHover { hovering in
                    if hovering {
                        hoveredSegmentID = seg.id
                    } else if hoveredSegmentID == seg.id {
                        hoveredSegmentID = nil
                    }
                }
            }
        }
    }

    private func formatNumber(_ bytes: Int64) -> String {
        let s = ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
        return s.split(separator: " ").first.map(String.init) ?? s
    }
    private func formatUnit(_ bytes: Int64) -> String {
        let s = ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
        let parts = s.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
        return parts.count > 1 ? String(parts[1]) : ""
    }
    private func formatPercent(_ pct: Double) -> String {
        if pct >= 1 { return String(format: "%.1f%%", pct) }
        if pct >= 0.1 { return String(format: "%.2f%%", pct) }
        return "<0.1%"
    }
}
