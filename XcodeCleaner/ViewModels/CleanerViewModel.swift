import AppKit
import Observation

enum SidebarItem: Hashable {
    case overview
    case category(CleanupCategory)
}

enum CleanupPhase {
    case idle
    case confirming(runningApps: [String])
    case running(done: Int, total: Int, current: String)
    case finished(CleanupReport)
}

@MainActor
@Observable
final class CleanerViewModel {
    private(set) var disk: DiskUsage?
    private(set) var diskError: String?
    private(set) var states: [CleanupCategory: CategoryState] = [:]
    private(set) var hasScanned = false
    var selection: Set<CleanupItem.ID> = []
    var sidebarSelection: SidebarItem? = .overview
    var phase: CleanupPhase = .idle

    @ObservationIgnored private var defaultsApplied: Set<CleanupCategory> = []
    @ObservationIgnored private var cleanupTask: Task<Void, Never>?

    @ObservationIgnored let locations: XcodeLocations
    @ObservationIgnored private let scanner: FileCategoryScanner
    @ObservationIgnored private let simctl: SimctlService
    @ObservationIgnored private let cleaner: CleanupService

    init(locations: XcodeLocations = XcodeLocations()) {
        self.locations = locations
        scanner = FileCategoryScanner(locations: locations)
        simctl = SimctlService(locations: locations)
        cleaner = CleanupService(locations: locations, simctl: simctl)
    }

    // MARK: - 조회

    func state(for category: CleanupCategory) -> CategoryState {
        states[category] ?? .idle
    }

    func items(in category: CleanupCategory) -> [CleanupItem] {
        state(for: category).result?.items ?? []
    }

    func totalBytes(in category: CleanupCategory) -> Int64 {
        state(for: category).result?.totalBytes ?? 0
    }

    var totalXcodeBytes: Int64 {
        CleanupCategory.allCases.reduce(0) { $0 + totalBytes(in: $1) }
    }

    var allItems: [CleanupItem] {
        CleanupCategory.allCases.flatMap { items(in: $0) }
    }

    var selectedItems: [CleanupItem] {
        allItems.filter { $0.isSelectable && selection.contains($0.id) }
    }

    var selectedBytes: Int64 {
        selectedItems.reduce(0) { $0 + $1.sizeBytes }
    }

    func selectedCount(in category: CleanupCategory) -> Int {
        items(in: category).filter { selection.contains($0.id) }.count
    }

    var isScanningAny: Bool {
        states.values.contains { $0.isScanning }
    }

    var isSheetPresented: Bool {
        if case .idle = phase { false } else { true }
    }

    private var staleDays: Int {
        let value = UserDefaults.standard.integer(forKey: SettingsKey.staleDays)
        return value > 0 ? value : SettingsKey.defaultStaleDays
    }

    // MARK: - 스캔

    func scanAll() async {
        await scan(Set(CleanupCategory.allCases))
    }

    func scan(_ categories: Set<CleanupCategory>) async {
        refreshDisk()
        hasScanned = true
        for category in categories { states[category] = .scanning }

        let scanner = scanner
        let simctl = simctl
        let needsDevices = categories.contains(.unavailableSimulators) || categories.contains(.simulatorDevices)
        let needsRuntimes = categories.contains(.simulatorRuntimes)

        await withTaskGroup(of: [CategoryScanResult].self) { group in
            for category in categories where !category.usesSimctl {
                group.addTask {
                    let result = await scanner.scan(category)
                    return [result]
                }
            }
            if needsDevices {
                group.addTask {
                    let results = await simctl.scanDevices()
                    return [results.unavailable, results.available]
                }
            }
            if needsRuntimes {
                group.addTask {
                    let result = await simctl.scanRuntimes()
                    return [result]
                }
            }
            for await results in group {
                for result in results { apply(result) }
            }
        }
        refreshDisk()
    }

    private func apply(_ result: CategoryScanResult) {
        let previousIDs = Set(items(in: result.category).map(\.id))
        let newIDs = Set(result.items.map(\.id))

        if result.items.isEmpty, let error = result.errors.first {
            states[result.category] = .failed(error)
        } else {
            states[result.category] = .loaded(result)
        }

        selection.subtract(previousIDs.subtracting(newIDs))
        if !defaultsApplied.contains(result.category) {
            defaultsApplied.insert(result.category)
            selection.formUnion(DefaultSelectionPolicy.recommendedIDs(for: result, staleDays: staleDays))
        }
    }

    func refreshDisk() {
        do {
            disk = try DiskUsageService.current()
            diskError = nil
        } catch {
            diskError = error.localizedDescription
        }
    }

    // MARK: - 선택

    func isSelected(_ item: CleanupItem) -> Bool {
        selection.contains(item.id)
    }

    func setSelected(_ item: CleanupItem, _ selected: Bool) {
        guard item.isSelectable else { return }
        if selected { selection.insert(item.id) } else { selection.remove(item.id) }
    }

    func selectAll(in category: CleanupCategory) {
        selection.formUnion(items(in: category).filter(\.isSelectable).map(\.id))
    }

    func deselectAll(in category: CleanupCategory) {
        selection.subtract(items(in: category).map(\.id))
    }

    func selectRecommended(in category: CleanupCategory) {
        guard let result = state(for: category).result else { return }
        deselectAll(in: category)
        selection.formUnion(DefaultSelectionPolicy.recommendedIDs(for: result, staleDays: staleDays))
    }

    func selectRecommendedEverywhere() {
        for category in CleanupCategory.allCases { selectRecommended(in: category) }
    }

    func deselectEverything() {
        selection.removeAll()
    }

    // MARK: - 정리

    func requestCleanup() {
        guard !selectedItems.isEmpty else { return }
        phase = .confirming(runningApps: Self.runningDeveloperApps())
    }

    func startCleanup(mode: DeleteMode) {
        let items = selectedItems.sorted { $0.sizeBytes > $1.sizeBytes }
        guard !items.isEmpty else { return }
        let cleaner = cleaner
        phase = .running(done: 0, total: items.count, current: items[0].name)

        cleanupTask = Task {
            var report = CleanupReport()
            for (index, item) in items.enumerated() {
                if Task.isCancelled {
                    report.wasStopped = true
                    break
                }
                phase = .running(done: index, total: items.count, current: item.name)
                do {
                    try await cleaner.remove(item, mode: mode)
                    report.freedBytes += item.sizeBytes
                    report.removedCount += 1
                    selection.remove(item.id)
                } catch {
                    report.failures.append(.init(name: item.name, reason: error.localizedDescription))
                }
            }
            phase = .finished(report)
            cleanupTask = nil
            await scan(Set(items.map(\.category)))
        }
    }

    func stopCleanup() {
        cleanupTask?.cancel()
    }

    func dismissSheet() {
        guard cleanupTask == nil else { return }
        phase = .idle
    }

    func revealInFinder(_ items: [CleanupItem]) {
        let urls = items.compactMap(\.url)
        guard !urls.isEmpty else { return }
        NSWorkspace.shared.activateFileViewerSelecting(urls)
    }

    /// 정리 전에 경고할 실행 중인 앱 이름.
    static func runningDeveloperApps() -> [String] {
        let watched: Set<String> = ["com.apple.dt.Xcode", "com.apple.iphonesimulator"]
        return NSWorkspace.shared.runningApplications
            .filter { app in
                if let id = app.bundleIdentifier, watched.contains(id) { return true }
                return app.localizedName == "Device Hub"
            }
            .compactMap(\.localizedName)
    }
}

extension CleanerViewModel {
    static var preview: CleanerViewModel {
        let model = CleanerViewModel()
        model.disk = .preview
        let result = CategoryScanResult(category: .derivedData, items: [.preview])
        model.states[.derivedData] = .loaded(result)
        model.selection = [CleanupItem.preview.id]
        return model
    }
}
