import Foundation
import Testing
@testable import XcodeCleaner

struct DirectorySizerTests {
    @Test func emptyFolderIsZero() throws {
        let home = try TemporaryHome()
        let folder = try home.makeFolder("empty")
        #expect(DirectorySizer.measure(folder).bytes == 0)
    }

    @Test func sumsNestedFiles() throws {
        let home = try TemporaryHome()
        try home.makeFile("tree/a.bin", bytes: 10_000)
        try home.makeFile("tree/sub/b.bin", bytes: 50_000)
        try home.makeFile("tree/sub/deeper/c.bin", bytes: 100_000)

        let size = DirectorySizer.measure(home.url.appending(path: "tree"))

        // 할당 크기는 블록 단위로 올림되므로 논리 크기 이상이다.
        #expect(size.bytes >= 160_000)
        #expect(size.bytes < 160_000 + 3 * 64 * 1024)
        #expect(size.latestModification != nil)
    }

    @Test func doesNotFollowSymlinks() throws {
        let home = try TemporaryHome()
        let big = try home.makeFile("outside/big.bin", bytes: 1_000_000)
        let folder = try home.makeFolder("tree")
        try FileManager.default.createSymbolicLink(
            at: folder.appending(path: "link"), withDestinationURL: big)

        #expect(DirectorySizer.measure(folder).bytes < 100_000)
    }

    @Test func measuresSingleFile() throws {
        let home = try TemporaryHome()
        let file = try home.makeFile("one.bin", bytes: 20_000)
        #expect(DirectorySizer.measure(file).bytes >= 20_000)
    }

    @Test func missingPathIsZero() throws {
        let home = try TemporaryHome()
        #expect(DirectorySizer.measure(home.url.appending(path: "nope")).bytes == 0)
    }
}
