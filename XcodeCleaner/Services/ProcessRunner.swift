import Foundation

/// 외부 명령을 셸 없이 실행한다.
struct ProcessRunner: Sendable {
    struct Output: Sendable {
        let status: Int32
        let stdout: Data
        let stderr: String
    }

    func run(_ executable: String, _ arguments: [String]) async throws -> Output {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    continuation.resume(returning: try Self.runBlocking(executable, arguments))
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private static func runBlocking(_ executable: String, _ arguments: [String]) throws -> Output {
        let process = Process()
        process.executableURL = URL(filePath: executable)
        process.arguments = arguments

        // 표준 에러는 임시 파일로 받아서 파이프가 가득 차 멈추는 일을 막는다.
        let errorURL = FileManager.default.temporaryDirectory
            .appending(path: "xcode-cleaner-\(UUID().uuidString).log")
        FileManager.default.createFile(atPath: errorURL.path, contents: nil)
        defer { try? FileManager.default.removeItem(at: errorURL) }
        let errorHandle = try FileHandle(forWritingTo: errorURL)
        defer { try? errorHandle.close() }

        let outPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errorHandle
        process.standardInput = FileHandle.nullDevice

        try process.run()
        let stdout = outPipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        let stderr = (try? String(contentsOf: errorURL, encoding: .utf8)) ?? ""
        return Output(status: process.terminationStatus, stdout: stdout, stderr: stderr)
    }
}
