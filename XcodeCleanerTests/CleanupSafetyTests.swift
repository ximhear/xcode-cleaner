import Foundation
import Testing
@testable import XcodeCleaner

struct PathSafetyTests {
    @Test func allowsItemsInsideRoots() throws {
        let home = try TemporaryHome()
        let locations = XcodeLocations(home: home.url)
        let item = try home.makeFolder("Library/Developer/Xcode/DerivedData/MyApp-abc")

        #expect(PathSafety.isAllowed(item, roots: locations.allowedDeletionRoots))
        #expect(PathSafety.isAllowed(locations.xcodeCaches, roots: locations.allowedDeletionRoots))
    }

    @Test func rejectsPathsOutsideRoots() throws {
        let home = try TemporaryHome()
        let locations = XcodeLocations(home: home.url)
        let roots = locations.allowedDeletionRoots

        #expect(!PathSafety.isAllowed(home.url, roots: roots))
        #expect(!PathSafety.isAllowed(home.url.appending(path: "Documents"), roots: roots))
        #expect(!PathSafety.isAllowed(
            locations.derivedData.appending(path: "../../../../Documents"), roots: roots))
        // 이름 앞부분만 같은 형제 폴더는 거부한다.
        #expect(!PathSafety.isAllowed(
            home.url.appending(path: "Library/Developer/Xcode/DerivedDataX"), roots: roots))
    }

    @Test func rejectsSymlinkPointingOutside() throws {
        let home = try TemporaryHome()
        let locations = XcodeLocations(home: home.url)
        let target = try home.makeFolder("Documents/Important")
        let derived = try home.makeFolder("Library/Developer/Xcode/DerivedData")
        let link = derived.appending(path: "Sneaky")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)

        #expect(!PathSafety.isAllowed(link, roots: locations.allowedDeletionRoots))
    }
}

struct CleanupServiceTests {
    @Test func permanentlyRemovesAllowedFolder() async throws {
        let home = try TemporaryHome()
        let locations = XcodeLocations(home: home.url)
        let service = CleanupService(locations: locations, simctl: SimctlService(locations: locations))
        let folder = try home.makeFolder("Library/Developer/Xcode/DerivedData/MyApp-abc")
        try home.makeFile("Library/Developer/Xcode/DerivedData/MyApp-abc/x.bin", bytes: 100)

        let item = CleanupItem(
            id: "test", category: .derivedData, name: "MyApp", detail: nil, url: folder,
            sizeBytes: 100, lastModified: nil, removal: .file(folder))
        try await service.remove(item, mode: .permanent)

        #expect(!home.exists("Library/Developer/Xcode/DerivedData/MyApp-abc"))
        #expect(home.exists("Library/Developer/Xcode/DerivedData"))
    }

    @Test func refusesToRemoveOutsideRoots() async throws {
        let home = try TemporaryHome()
        let locations = XcodeLocations(home: home.url)
        let service = CleanupService(locations: locations, simctl: SimctlService(locations: locations))
        let folder = try home.makeFolder("Documents/Keep")

        let item = CleanupItem(
            id: "test", category: .derivedData, name: "Keep", detail: nil, url: folder,
            sizeBytes: 0, lastModified: nil, removal: .file(folder))

        await #expect(throws: CleanupError.self) {
            try await service.remove(item, mode: .permanent)
        }
        #expect(home.exists("Documents/Keep"))
    }
}

struct DefaultSelectionPolicyTests {
    private func item(_ name: String, daysAgo: Double?, category: CleanupCategory = .derivedData) -> CleanupItem {
        CleanupItem(
            id: CleanupItem.makeID(category, name), category: category, name: name, detail: nil,
            url: nil, sizeBytes: 1, lastModified: daysAgo.map { Date.now.addingTimeInterval(-$0 * 86_400) },
            removal: .file(URL(filePath: "/tmp/\(name)")))
    }

    @Test func derivedDataPicksStaleOnly() {
        let result = CategoryScanResult(category: .derivedData, items: [
            item("fresh", daysAgo: 2), item("stale", daysAgo: 45), item("unknown", daysAgo: nil),
        ])
        let ids = DefaultSelectionPolicy.recommendedIDs(for: result, staleDays: 30)
        #expect(ids == [CleanupItem.makeID(.derivedData, "stale"), CleanupItem.makeID(.derivedData, "unknown")])
    }

    @Test func highRiskCategoriesPickNothing() {
        for category in [CleanupCategory.archives, .simulatorDevices] {
            let result = CategoryScanResult(category: category, items: [item("a", daysAgo: 400, category: category)])
            #expect(DefaultSelectionPolicy.recommendedIDs(for: result).isEmpty)
        }
    }

    @Test func numericVersionCompare() {
        #expect(DefaultSelectionPolicy.isNewer("27.10", than: "27.2"))
        #expect(!DefaultSelectionPolicy.isNewer("18.4", than: "27.2"))
    }
}
