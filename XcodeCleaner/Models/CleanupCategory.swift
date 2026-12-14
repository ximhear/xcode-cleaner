import Foundation

/// 지웠을 때의 비용. 낮음은 Xcode가 다시 만들고, 높음은 되살릴 수 없는 데이터가 있다.
enum RiskLevel: Int, Sendable, Comparable, CaseIterable {
    case low
    case medium
    case high

    static func < (lhs: RiskLevel, rhs: RiskLevel) -> Bool { lhs.rawValue < rhs.rawValue }

    var title: String {
        switch self {
        case .low: String(localized: "낮음")
        case .medium: String(localized: "중간")
        case .high: String(localized: "높음")
        }
    }
}

/// 정리 대상 카테고리. 순서는 사이드바 표시 순서다.
enum CleanupCategory: String, CaseIterable, Identifiable, Sendable, Codable {
    case derivedData
    case simulatorRuntimes
    case unavailableSimulators
    case simulatorDevices
    case simulatorCaches
    case deviceSupport
    case archives
    case previews
    case xcodeCaches
    case swiftPMCaches
    case deviceLogs
    case documentationCache

    var id: String { rawValue }

    /// simctl로 다루는 카테고리. 나머지는 파일 시스템 스캔.
    var usesSimctl: Bool {
        switch self {
        case .simulatorRuntimes, .unavailableSimulators, .simulatorDevices: true
        default: false
        }
    }

    static var fileBased: [CleanupCategory] { allCases.filter { !$0.usesSimctl } }

    var title: String {
        switch self {
        case .derivedData: String(localized: "DerivedData")
        case .simulatorRuntimes: String(localized: "시뮬레이터 런타임")
        case .unavailableSimulators: String(localized: "사용 불가 시뮬레이터")
        case .simulatorDevices: String(localized: "시뮬레이터 기기")
        case .simulatorCaches: String(localized: "시뮬레이터 캐시")
        case .deviceSupport: String(localized: "기기 지원 파일")
        case .archives: String(localized: "아카이브")
        case .previews: String(localized: "SwiftUI 프리뷰")
        case .xcodeCaches: String(localized: "Xcode 캐시")
        case .swiftPMCaches: String(localized: "SwiftPM 캐시")
        case .deviceLogs: String(localized: "기기 로그")
        case .documentationCache: String(localized: "문서 캐시")
        }
    }

    var summary: String {
        switch self {
        case .derivedData:
            String(localized: "빌드할 때 생기는 중간 산출물과 인덱스예요. 지워도 다음 빌드 때 다시 만들어져요.")
        case .simulatorRuntimes:
            String(localized: "시뮬레이터 OS 이미지예요. 지우면 필요할 때 Xcode에서 다시 내려받아야 해요.")
        case .unavailableSimulators:
            String(localized: "설치된 런타임이 없어 더 이상 실행할 수 없는 시뮬레이터예요.")
        case .simulatorDevices:
            String(localized: "시뮬레이터 기기와 그 안의 앱, 데이터예요. 지우면 기기 안의 데이터가 사라져요.")
        case .simulatorCaches:
            String(localized: "시뮬레이터가 쓰는 캐시예요. 필요하면 다시 만들어져요.")
        case .deviceSupport:
            String(localized: "실제 기기를 연결할 때 받은 디버그 심볼이에요. 기기를 다시 연결하면 다시 받아요.")
        case .archives:
            String(localized: "배포용 아카이브와 dSYM이에요. 출시한 버전의 크래시 분석에 필요할 수 있어요.")
        case .previews:
            String(localized: "SwiftUI 프리뷰용 시뮬레이터와 빌드예요. 프리뷰를 열면 다시 만들어져요.")
        case .xcodeCaches:
            String(localized: "Xcode 앱 캐시예요. 지워도 Xcode가 다시 만들어요.")
        case .swiftPMCaches:
            String(localized: "Swift 패키지 저장소 캐시예요. 지우면 패키지를 다시 내려받아요.")
        case .deviceLogs:
            String(localized: "연결했던 기기에서 가져온 로그와 크래시 리포트예요.")
        case .documentationCache:
            String(localized: "Xcode 문서 뷰어 캐시예요.")
        }
    }

    var risk: RiskLevel {
        switch self {
        case .simulatorDevices, .archives: .high
        case .simulatorRuntimes, .deviceSupport: .medium
        default: .low
        }
    }

    var systemImage: String {
        switch self {
        case .derivedData: "hammer"
        case .simulatorRuntimes: "externaldrive"
        case .unavailableSimulators: "iphone.slash"
        case .simulatorDevices: "iphone"
        case .simulatorCaches: "iphone.badge.play"
        case .deviceSupport: "cable.connector"
        case .archives: "archivebox"
        case .previews: "eye"
        case .xcodeCaches: "tray.full"
        case .swiftPMCaches: "shippingbox"
        case .deviceLogs: "doc.text"
        case .documentationCache: "book"
        }
    }
}
