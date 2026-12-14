import Foundation

/// Xcode가 쓰는 폴더 위치. 테스트에서는 가짜 홈을 넣는다.
struct XcodeLocations: Sendable {
    let home: URL

    init(home: URL = FileManager.default.homeDirectoryForCurrentUser) {
        self.home = home
    }

    private func path(_ relative: String) -> URL {
        home.appending(path: relative, directoryHint: .isDirectory)
    }

    var derivedData: URL { path("Library/Developer/Xcode/DerivedData") }
    var archives: URL { path("Library/Developer/Xcode/Archives") }
    var previews: URL { path("Library/Developer/Xcode/UserData/Previews") }
    var deviceLogs: URL { path("Library/Developer/Xcode/iOS Device Logs") }
    var documentationCache: URL { path("Library/Developer/Xcode/DocumentationCache") }
    var simulatorDevices: URL { path("Library/Developer/CoreSimulator/Devices") }
    var simulatorCaches: URL { path("Library/Developer/CoreSimulator/Caches") }
    var xcodeCaches: URL { path("Library/Caches/com.apple.dt.Xcode") }
    var swiftPMCaches: URL { path("Library/Caches/org.swift.swiftpm") }

    /// 플랫폼 이름과 기기 지원 폴더.
    var deviceSupportRoots: [(platform: String, url: URL)] {
        ["iOS", "watchOS", "tvOS", "visionOS", "macOS"].map {
            ($0, path("Library/Developer/Xcode/\($0) DeviceSupport"))
        }
    }

    /// 파일 삭제를 허용하는 루트. 이 아래(또는 자기 자신)만 지울 수 있다.
    var allowedDeletionRoots: [URL] {
        [derivedData, archives, previews, deviceLogs, documentationCache,
         simulatorCaches, xcodeCaches, swiftPMCaches]
            + deviceSupportRoots.map(\.url)
    }

    /// 단일 폴더 하나를 항목으로 보여주는 카테고리의 폴더.
    func wholeFolder(for category: CleanupCategory) -> URL? {
        switch category {
        case .xcodeCaches: xcodeCaches
        case .swiftPMCaches: swiftPMCaches
        case .deviceLogs: deviceLogs
        case .documentationCache: documentationCache
        default: nil
        }
    }
}
