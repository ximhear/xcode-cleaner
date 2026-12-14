import Foundation

// MARK: - simctl JSON

/// `xcrun simctl list devices -j`
struct SimctlDeviceList: Decodable, Sendable {
    let devices: [String: [SimctlDevice]]
}

struct SimctlDevice: Decodable, Sendable {
    let udid: String
    let name: String
    let state: String
    let isAvailable: Bool?
    let availabilityError: String?
    let dataPathSize: Int64?
    let lastBootedAt: String?
}

/// `xcrun simctl runtime list -j`의 값. 최상위는 `[식별자: SimctlRuntime]`.
struct SimctlRuntime: Decodable, Sendable {
    let identifier: String
    let version: String?
    let build: String?
    let platformIdentifier: String?
    let runtimeIdentifier: String?
    let sizeBytes: Int64?
    let deletable: Bool?
    let state: String?
    let lastUsedAt: String?
}

enum SimctlError: LocalizedError {
    case commandFailed(command: String, message: String)

    var errorDescription: String? {
        switch self {
        case .commandFailed(let command, let message):
            let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty
                ? String(localized: "\(command) 명령이 실패했어요.")
                : trimmed
        }
    }
}

// MARK: - 파싱과 항목 변환 (테스트 대상)

enum SimctlParsing {
    static func decodeDevices(_ data: Data) throws -> SimctlDeviceList {
        try JSONDecoder().decode(SimctlDeviceList.self, from: data)
    }

    static func decodeRuntimes(_ data: Data) throws -> [String: SimctlRuntime] {
        try JSONDecoder().decode([String: SimctlRuntime].self, from: data)
    }

    /// `com.apple.CoreSimulator.SimRuntime.iOS-18-2` → `iOS 18.2`
    static func runtimeDisplayName(_ identifier: String) -> String {
        guard let range = identifier.range(of: "SimRuntime.") else { return identifier }
        let parts = identifier[range.upperBound...].split(separator: "-")
        guard let platform = parts.first else { return identifier }
        // `iOS-27-2-iPhone19-4`처럼 기기 전용 런타임은 숫자 뒤에 기기 이름이 붙는다.
        let rest = parts.dropFirst()
        let numeric = rest.prefix { $0.allSatisfy(\.isNumber) }
        let device = rest.dropFirst(numeric.count).joined(separator: "-")
        var name = String(platform)
        if !numeric.isEmpty { name += " " + numeric.joined(separator: ".") }
        if !device.isEmpty { name += " (\(device))" }
        return name
    }

    /// `com.apple.platform.iphonesimulator` → `iOS`
    static func platformName(_ platformIdentifier: String?, fallback: String?) -> String {
        let suffix = platformIdentifier?.split(separator: ".").last.map(String.init) ?? ""
        return switch suffix {
        case "iphonesimulator": "iOS"
        case "watchsimulator": "watchOS"
        case "appletvsimulator": "tvOS"
        case "xrsimulator": "visionOS"
        default: fallback?.split(separator: " ").first.map(String.init) ?? "?"
        }
    }

    static func date(_ string: String?) -> Date? {
        guard let string else { return nil }
        if let date = try? Date(string, strategy: .iso8601) { return date }
        let fractional = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
        return try? Date(string, strategy: fractional)
    }

    /// 기기 목록을 (사용 불가, 사용 가능) 두 카테고리 항목으로 나눈다.
    static func deviceItems(
        _ list: SimctlDeviceList,
        size: (SimctlDevice) -> DirectorySize
    ) -> (unavailable: [CleanupItem], available: [CleanupItem]) {
        var unavailable: [CleanupItem] = []
        var available: [CleanupItem] = []
        for (runtimeKey, devices) in list.devices {
            let runtimeName = runtimeDisplayName(runtimeKey)
            for device in devices {
                let isAvailable = device.isAvailable ?? true
                let category: CleanupCategory = isAvailable ? .simulatorDevices : .unavailableSimulators
                let measured = size(device)
                var item = CleanupItem(
                    id: CleanupItem.makeID(category, device.udid),
                    category: category,
                    name: device.name,
                    detail: isAvailable ? runtimeName : (device.availabilityError ?? runtimeName),
                    url: nil,
                    sizeBytes: measured.bytes,
                    lastModified: date(device.lastBootedAt) ?? measured.latestModification,
                    removal: .simulatorDevice(udid: device.udid)
                )
                item.groupKey = runtimeName
                if device.state == "Booted" {
                    item.disabledReason = String(localized: "실행 중인 시뮬레이터예요. 종료한 뒤 지울 수 있어요.")
                }
                if isAvailable { available.append(item) } else { unavailable.append(item) }
            }
        }
        return (unavailable, available)
    }

    static func runtimeItems(_ runtimes: [String: SimctlRuntime]) -> [CleanupItem] {
        runtimes.values.map { runtime in
            let name = runtime.runtimeIdentifier.map(runtimeDisplayName)
                ?? [platformName(runtime.platformIdentifier, fallback: nil), runtime.version ?? ""]
                    .joined(separator: " ")
            var item = CleanupItem(
                id: CleanupItem.makeID(.simulatorRuntimes, runtime.identifier),
                category: .simulatorRuntimes,
                name: name,
                detail: runtime.build.map { String(localized: "빌드 \($0)") },
                url: nil,
                sizeBytes: runtime.sizeBytes ?? 0,
                lastModified: date(runtime.lastUsedAt),
                removal: .simulatorRuntime(identifier: runtime.identifier)
            )
            item.groupKey = platformName(runtime.platformIdentifier, fallback: name)
            item.version = runtime.version
            if runtime.deletable == false {
                item.disabledReason = String(localized: "시스템이 관리하는 런타임이라 지울 수 없어요.")
            }
            return item
        }
    }
}

// MARK: - 서비스

struct SimctlService: Sendable {
    let locations: XcodeLocations
    var runner = ProcessRunner()

    private static let xcrun = "/usr/bin/xcrun"

    private func simctl(_ arguments: [String]) async throws -> Data {
        let output = try await runner.run(Self.xcrun, ["simctl"] + arguments)
        guard output.status == 0 else {
            throw SimctlError.commandFailed(
                command: "simctl " + arguments.joined(separator: " "),
                message: output.stderr
            )
        }
        return output.stdout
    }

    @concurrent
    func scanDevices() async -> (unavailable: CategoryScanResult, available: CategoryScanResult) {
        var unavailable = CategoryScanResult(category: .unavailableSimulators, items: [])
        var available = CategoryScanResult(category: .simulatorDevices, items: [])
        do {
            let list = try SimctlParsing.decodeDevices(try await simctl(["list", "devices", "-j"]))
            let devicesRoot = locations.simulatorDevices
            let items = SimctlParsing.deviceItems(list) { device in
                let folder = devicesRoot.appending(path: device.udid, directoryHint: .isDirectory)
                let measured = DirectorySizer.measure(folder)
                if measured.bytes > 0 { return measured }
                return DirectorySize(bytes: device.dataPathSize ?? 0, latestModification: nil)
            }
            unavailable.items = items.unavailable
            available.items = items.available
        } catch {
            unavailable.errors.append(error.localizedDescription)
            available.errors.append(error.localizedDescription)
        }
        return (unavailable, available)
    }

    @concurrent
    func scanRuntimes() async -> CategoryScanResult {
        var result = CategoryScanResult(category: .simulatorRuntimes, items: [])
        do {
            let runtimes = try SimctlParsing.decodeRuntimes(try await simctl(["runtime", "list", "-j"]))
            result.items = SimctlParsing.runtimeItems(runtimes)
        } catch {
            result.errors.append(error.localizedDescription)
        }
        return result
    }

    func deleteDevice(udid: String) async throws {
        _ = try await simctl(["delete", udid])
    }

    func deleteRuntime(identifier: String) async throws {
        _ = try await simctl(["runtime", "delete", identifier])
    }
}
