import Foundation

enum CleanupError: LocalizedError {
    case outsideAllowedRoots(String)

    var errorDescription: String? {
        switch self {
        case .outsideAllowedRoots(let path):
            String(localized: "허용된 Xcode 폴더 밖의 경로라 지우지 않았어요: \(path)")
        }
    }
}

/// 삭제 대상이 허용된 루트 아래에 있는지 검사한다.
enum PathSafety {
    static func isAllowed(_ url: URL, roots: [URL]) -> Bool {
        let candidate = canonicalPath(url)
        return roots.contains { root in
            let rootPath = canonicalPath(root)
            guard rootPath.count > 1 else { return false }
            return candidate == rootPath || candidate.hasPrefix(rootPath + "/")
        }
    }

    private static func canonicalPath(_ url: URL) -> String {
        var path = url.standardizedFileURL.resolvingSymlinksInPath().path
        while path.count > 1 && path.hasSuffix("/") { path.removeLast() }
        return path
    }
}

/// 선택한 항목을 지운다.
struct CleanupService: Sendable {
    let locations: XcodeLocations
    let simctl: SimctlService

    @concurrent
    func remove(_ item: CleanupItem, mode: DeleteMode) async throws {
        switch item.removal {
        case .file(let url):
            guard PathSafety.isAllowed(url, roots: locations.allowedDeletionRoots) else {
                throw CleanupError.outsideAllowedRoots(url.path)
            }
            switch mode {
            case .trash:
                try FileManager.default.trashItem(at: url, resultingItemURL: nil)
            case .permanent:
                try FileManager.default.removeItem(at: url)
            }
        case .simulatorDevice(let udid):
            try await simctl.deleteDevice(udid: udid)
        case .simulatorRuntime(let identifier):
            try await simctl.deleteRuntime(identifier: identifier)
        }
    }
}
