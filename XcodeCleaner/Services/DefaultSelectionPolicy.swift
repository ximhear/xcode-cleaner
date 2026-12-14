import Foundation

/// 처음 스캔했을 때 미리 체크할 항목을 고른다. 기획서 5장의 "기본 선택" 열.
enum DefaultSelectionPolicy {
    static func recommendedIDs(
        for result: CategoryScanResult,
        now: Date = .now,
        staleDays: Int = SettingsKey.defaultStaleDays
    ) -> Set<CleanupItem.ID> {
        let selectable = result.items.filter(\.isSelectable)
        let cutoff = now.addingTimeInterval(-Double(staleDays) * 86_400)

        let picked: [CleanupItem] = switch result.category {
        case .derivedData, .deviceSupport:
            selectable.filter { ($0.lastModified ?? .distantPast) < cutoff }
        case .simulatorRuntimes:
            notLatestPerGroup(selectable, all: result.items)
        case .simulatorDevices, .archives:
            []
        case .unavailableSimulators, .simulatorCaches, .previews,
             .xcodeCaches, .swiftPMCaches, .deviceLogs, .documentationCache:
            selectable
        }
        return Set(picked.map(\.id))
    }

    /// 플랫폼마다 가장 높은 버전 하나는 남기고 나머지를 고른다.
    private static func notLatestPerGroup(_ selectable: [CleanupItem], all: [CleanupItem]) -> [CleanupItem] {
        var latest: [String: String] = [:]
        for item in all {
            guard let group = item.groupKey, let version = item.version else { continue }
            if let current = latest[group], isNewer(current, than: version) { continue }
            latest[group] = version
        }
        return selectable.filter { item in
            guard let group = item.groupKey, let version = item.version else { return false }
            return latest[group] != version
        }
    }

    static func isNewer(_ lhs: String, than rhs: String) -> Bool {
        lhs.compare(rhs, options: .numeric) == .orderedDescending
    }
}
