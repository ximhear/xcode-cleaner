import Foundation

/// 시동 디스크 요약.
struct DiskUsage: Sendable, Equatable {
    let volumeName: String
    let totalBytes: Int64
    let availableBytes: Int64

    var usedBytes: Int64 { max(0, totalBytes - availableBytes) }

    static let preview = DiskUsage(
        volumeName: "Macintosh HD",
        totalBytes: 994_000_000_000,
        availableBytes: 582_000_000_000
    )
}

enum DeleteMode: String, CaseIterable, Sendable {
    case trash
    case permanent

    var title: String {
        switch self {
        case .trash: String(localized: "휴지통으로 이동")
        case .permanent: String(localized: "영구 삭제")
        }
    }
}

/// 정리 결과.
struct CleanupReport: Sendable {
    struct Failure: Identifiable, Sendable {
        let id = UUID()
        let name: String
        let reason: String
    }

    var freedBytes: Int64 = 0
    var removedCount = 0
    var failures: [Failure] = []
    var wasStopped = false
}

enum SettingsKey {
    static let deleteMode = "deleteMode"
    static let staleDays = "staleDays"
    static let autoScan = "autoScan"

    static let defaultStaleDays = 30
}

extension Int64 {
    /// Finder와 같은 방식의 크기 문자열.
    var byteString: String { formatted(.byteCount(style: .file)) }
}
