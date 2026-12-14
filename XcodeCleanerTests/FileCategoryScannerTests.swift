import Foundation
import Testing
@testable import XcodeCleaner

struct FileCategoryScannerTests {
    @Test func missingFoldersGiveEmptyResultsWithoutErrors() throws {
        let home = try TemporaryHome()
        let scanner = FileCategoryScanner(locations: XcodeLocations(home: home.url))

        for category in CleanupCategory.fileBased {
            let result = scanner.scanSync(category)
            #expect(result.items.isEmpty, "\(category)")
            #expect(result.errors.isEmpty, "\(category)")
        }
    }

    @Test func derivedDataItemsUseProjectNameAndWorkspacePath() throws {
        let home = try TemporaryHome()
        let folder = "Library/Developer/Xcode/DerivedData/MyApp-abcdefghijklmnopqrstuvwxyz12"
        try home.makeFile("\(folder)/Build/Products/app.bin", bytes: 30_000)
        let plist = try PropertyListSerialization.data(
            fromPropertyList: ["WorkspacePath": "/Users/me/MyApp/MyApp.xcodeproj"],
            format: .xml, options: 0)
        try plist.write(to: home.url.appending(path: "\(folder)/info.plist"))
        try home.makeFile("Library/Developer/Xcode/DerivedData/ModuleCache.noindex/x.pcm", bytes: 5_000)

        let result = FileCategoryScanner(locations: XcodeLocations(home: home.url)).scanSync(.derivedData)

        #expect(result.items.count == 2)
        let app = try #require(result.items.first { $0.name == "MyApp" })
        #expect(app.detail == "/Users/me/MyApp/MyApp.xcodeproj")
        #expect(app.sizeBytes >= 30_000)
        #expect(result.items.contains { $0.name == "ModuleCache.noindex" })
    }

    @Test func deviceSupportGroupsByPlatform() throws {
        let home = try TemporaryHome()
        try home.makeFile("Library/Developer/Xcode/iOS DeviceSupport/iPhone15,2 18.1 (22B83)/Symbols/a", bytes: 1_000)
        try home.makeFile("Library/Developer/Xcode/watchOS DeviceSupport/Watch7,1 11.0 (22R349)/Symbols/a", bytes: 1_000)

        let result = FileCategoryScanner(locations: XcodeLocations(home: home.url)).scanSync(.deviceSupport)

        #expect(Set(result.items.compactMap(\.groupKey)) == ["iOS", "watchOS"])
    }

    @Test func archivesReadInfoPlist() throws {
        let home = try TemporaryHome()
        let archive = "Library/Developer/Xcode/Archives/2026-12-01/MyApp 2026-12-01 10.00.xcarchive"
        try home.makeFile("\(archive)/Products/app.bin", bytes: 2_000)
        let info: [String: Any] = [
            "Name": "MyApp",
            "ApplicationProperties": ["CFBundleShortVersionString": "1.2", "CFBundleVersion": "34"],
        ]
        let data = try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
        try data.write(to: home.url.appending(path: "\(archive)/Info.plist"))

        let result = FileCategoryScanner(locations: XcodeLocations(home: home.url)).scanSync(.archives)

        let item = try #require(result.items.first)
        #expect(item.name == "MyApp")
        #expect(item.detail == "1.2 (34)")
    }

    @Test func wholeFolderCategoryIsOneItem() throws {
        let home = try TemporaryHome()
        try home.makeFile("Library/Caches/com.apple.dt.Xcode/a/b.db", bytes: 4_000)
        try home.makeFile("Library/Caches/com.apple.dt.Xcode/c.db", bytes: 4_000)

        let result = FileCategoryScanner(locations: XcodeLocations(home: home.url)).scanSync(.xcodeCaches)

        #expect(result.items.count == 1)
        #expect(result.items[0].detail == "~/Library/Caches/com.apple.dt.Xcode")
        #expect(result.items[0].sizeBytes >= 8_000)
    }

    @Test func derivedDataNameKeepsShortSuffix() {
        let info = FileCategoryScanner.derivedDataInfo(URL(filePath: "/tmp/My-App"))
        #expect(info.name == "My-App")
    }
}
