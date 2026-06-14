import Foundation
import AppKit

@MainActor
final class StorageViewModel: ObservableObject {
    enum State: Equatable {
        case idle
        case scanning
        case loaded
        case deleting(progress: Int, total: Int)
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var capacity: DiskCapacity?
    @Published private(set) var reports: [StorageCategory: StorageReport] = [:]
    @Published private(set) var anyPermissionDenied: Bool = false
    @Published var permissionBannerDismissed: Bool = false

    private let analyzer: StorageAnalyzer
    private let trash: TrashService
    private let logger: OperationLogger
    private var scanTask: Task<Void, Never>?

    init(
        analyzer: StorageAnalyzer = StorageAnalyzer(),
        trash: TrashService = TrashService(),
        logger: OperationLogger = OperationLogger()
    ) {
        self.analyzer = analyzer
        self.trash = trash
        self.logger = logger
    }

    /// Sum of sizes across all categories we have reports for. May be < capacity.usedBytes since
    /// some on-disk data (macOS system files, snapshots) isn't covered yet.
    var totalCategorizedBytes: Int64 {
        reports.values.reduce(0) { $0 + $1.totalSize }
    }

    var unaccountedBytes: Int64 {
        guard let capacity else { return 0 }
        let scannedTotal = reports
            .filter { $0.key != .other }
            .values
            .reduce(Int64(0)) { $0 + $1.totalSize }
        return max(0, capacity.usedBytes - scannedTotal)
    }

    /// Synthesizes the `.other` report from total used - sum of every other category.
    /// Should be called after scan completion or after any per-category report changes.
    private func synthesizeOtherReport() {
        guard let capacity else { return }
        let scannedTotal = reports
            .filter { $0.key != .other }
            .values
            .reduce(Int64(0)) { $0 + $1.totalSize }
        let unaccounted = max(0, capacity.usedBytes - scannedTotal)
        if unaccounted > 0 {
            reports[.other] = StorageReport(
                category: .other,
                topItems: [],
                totalSize: unaccounted,
                totalItemCount: 0,
                permissionDenied: false,
                scanError: nil
            )
        } else {
            reports.removeValue(forKey: .other)
        }
    }

    func startScan() {
        guard scanTask == nil else { return }
        state = .scanning
        reports = [:]
        anyPermissionDenied = false
        capacity = DiskCapacityProbe.probeRootVolume()

        scanTask = Task { [weak self] in
            guard let self else { return }
            let (stream, continuation) = AsyncStream<StorageReport>.makeStream()

            let collectTask = Task { @MainActor [weak self] in
                guard let self else { return }
                for await report in stream {
                    self.reports[report.category] = report
                    if report.permissionDenied { self.anyPermissionDenied = true }
                }
            }

            await self.analyzer.analyze(progress: continuation)
            _ = await collectTask.value

            await MainActor.run {
                self.synthesizeOtherReport()
                self.state = .loaded
                self.scanTask = nil
            }
        }
    }

    func rescanCategory(_ category: StorageCategory) {
        guard let scanner = defaultScanner(for: category) else { return }
        let analyzer = StorageAnalyzer(scanners: [scanner])
        Task { [weak self] in
            guard let self else { return }
            let (stream, continuation) = AsyncStream<StorageReport>.makeStream()
            let collectTask = Task { @MainActor [weak self] in
                guard let self else { return }
                for await report in stream {
                    self.reports[report.category] = report
                }
            }
            await analyzer.analyze(progress: continuation)
            _ = await collectTask.value
            await MainActor.run {
                self.capacity = DiskCapacityProbe.probeRootVolume()
                self.synthesizeOtherReport()
            }
        }
    }

    private func defaultScanner(for category: StorageCategory) -> (any StorageScanner)? {
        switch category {
        case .applications: return ApplicationsScanner()
        case .developer:    return DeveloperScanner()
        case .documents:    return DocumentsScanner()
        case .downloads:    return DownloadsScanner()
        case .desktop:      return DesktopScanner()
        case .photos:       return PhotosScanner()
        case .media:        return MediaScanner()
        case .mail:         return MailScanner()
        case .iCloudDrive:  return iCloudDriveScanner()
        case .trash:        return TrashScanner()
        case .timeMachine:  return TimeMachineScanner()
        case .systemData:   return SystemDataScanner()
        case .other:        return nil  // synthesized post-scan, no scanner
        }
    }

    func delete(items: [StorageItem]) async {
        guard !items.isEmpty else { return }
        let category = items.first!.category
        state = .deleting(progress: 0, total: items.count)
        let outcome = await trash.moveToTrash(items)
        let succeededURLs = Set(outcome.succeeded)
        let logItems = items
            .filter { succeededURLs.contains($0.url) }
            .map { OperationLogger.TrashLogItem(url: $0.url, size: $0.size) }
        await logger.logTrash(category: category, succeeded: logItems, failed: outcome.failed)
        state = .loaded
        rescanCategory(category)
    }
}
