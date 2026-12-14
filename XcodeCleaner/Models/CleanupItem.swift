import Foundation

/// 정리 목록의 한 줄.
struct CleanupItem: Identifiable, Hashable, Sendable {
    /// 항목을 지우는 방법.
    enum Removal: Hashable, Sendable {
        case file(URL)
        case simulatorDevice(udid: String)
        case simulatorRuntime(identifier: String)

        var usesSimctl: Bool {
            if case .file = self { false } else { true }
        }
    }

    let id: String
    let category: CleanupCategory
    let name: String
    let detail: String?
    let url: URL?
    let sizeBytes: Int64
    let lastModified: Date?
    let removal: Removal
    /// 같은 종류끼리 묶는 키. 런타임과 기기 지원 파일의 플랫폼 이름.
    var groupKey: String? = nil
    /// 버전 문자열. 런타임에서 플랫폼별 최신 판단에 쓴다.
    var version: String? = nil
    /// 값이 있으면 선택할 수 없고, 이유를 보여준다.
    var disabledReason: String? = nil

    var isSelectable: Bool { disabledReason == nil }

    /// 정렬용. 날짜가 없으면 가장 오래된 것으로 본다.
    var sortDate: Date { lastModified ?? .distantPast }

    static func makeID(_ category: CleanupCategory, _ key: String) -> String {
        "\(category.rawValue):\(key)"
    }
}

/// 카테고리 하나의 스캔 결과.
struct CategoryScanResult: Sendable {
    let category: CleanupCategory
    var items: [CleanupItem]
    var errors: [String] = []

    var totalBytes: Int64 { items.reduce(0) { $0 + $1.sizeBytes } }
}

/// 카테고리 화면 상태.
enum CategoryState: Sendable {
    case idle
    case scanning
    case loaded(CategoryScanResult)
    case failed(String)

    var result: CategoryScanResult? {
        if case .loaded(let result) = self { result } else { nil }
    }

    var isScanning: Bool {
        if case .scanning = self { true } else { false }
    }
}

extension CleanupItem {
    static let preview = CleanupItem(
        id: makeID(.derivedData, "/preview/MyApp"),
        category: .derivedData,
        name: "MyApp",
        detail: "~/Projects/MyApp/MyApp.xcodeproj",
        url: nil,
        sizeBytes: 12_100_000_000,
        lastModified: .now.addingTimeInterval(-3 * 86_400),
        removal: .file(URL(filePath: "/preview/MyApp"))
    )
}
