import Foundation

/// 테스트마다 새 임시 폴더를 가짜 홈으로 쓴다. 실제 사용자 폴더는 건드리지 않는다.
final class TemporaryHome {
    let url: URL

    init() throws {
        url = FileManager.default.temporaryDirectory
            .appending(path: "XcodeCleanerTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    deinit {
        try? FileManager.default.removeItem(at: url)
    }

    @discardableResult
    func makeFolder(_ relative: String) throws -> URL {
        let folder = url.appending(path: relative, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    @discardableResult
    func makeFile(_ relative: String, bytes: Int) throws -> URL {
        let file = url.appending(path: relative)
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(repeating: 0x41, count: bytes).write(to: file)
        return file
    }

    func exists(_ relative: String) -> Bool {
        FileManager.default.fileExists(atPath: url.appending(path: relative).path)
    }
}
