import Foundation

actor StorageAnalyzer {
    private let scanners: [any StorageScanner]

    init(scanners: [any StorageScanner]? = nil) {
        if let scanners {
            self.scanners = scanners
        } else {
            self.scanners = [
                ApplicationsScanner(),
                DeveloperScanner(),
                DocumentsScanner(),
                DownloadsScanner(),
                DesktopScanner(),
                PhotosScanner(),
                MediaScanner(),
                MailScanner(),
                iCloudDriveScanner(),
                TrashScanner(),
                TimeMachineScanner(),
                SystemDataScanner()
            ]
        }
    }

    func analyze(progress: AsyncStream<StorageReport>.Continuation?) async {
        await withTaskGroup(of: StorageReport.self) { group in
            for scanner in scanners {
                group.addTask { await scanner.scan() }
            }
            for await report in group {
                progress?.yield(report)
            }
            progress?.finish()
        }
    }
}
