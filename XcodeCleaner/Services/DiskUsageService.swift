import Foundation

enum DiskUsageService {
    /// `url`이 있는 볼륨(기본: 홈 폴더가 있는 시동 디스크)의 용량.
    static func current(for url: URL = FileManager.default.homeDirectoryForCurrentUser) throws -> DiskUsage {
        let values = try url.resourceValues(forKeys: [
            .volumeLocalizedNameKey,
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey,
        ])
        let total = Int64(values.volumeTotalCapacity ?? 0)
        let available = values.volumeAvailableCapacityForImportantUsage
            ?? Int64(values.volumeAvailableCapacity ?? 0)
        return DiskUsage(
            volumeName: values.volumeLocalizedName ?? String(localized: "시동 디스크"),
            totalBytes: total,
            availableBytes: available
        )
    }
}
