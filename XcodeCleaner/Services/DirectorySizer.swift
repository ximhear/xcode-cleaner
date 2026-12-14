import Foundation

struct DirectorySize: Sendable, Equatable {
    var bytes: Int64 = 0
    var latestModification: Date?
}

/// 폴더가 디스크에서 실제로 차지하는 크기를 잰다. 심볼릭 링크는 따라가지 않는다.
enum DirectorySizer {
    private static let keys: [URLResourceKey] = [
        .isRegularFileKey, .isSymbolicLinkKey, .totalFileAllocatedSizeKey,
        .fileAllocatedSizeKey, .contentModificationDateKey,
    ]

    static func measure(_ url: URL) -> DirectorySize {
        var result = DirectorySize()
        guard let values = try? url.resourceValues(forKeys: Set(keys)) else { return result }
        if values.isSymbolicLink == true { return result }
        result.latestModification = values.contentModificationDate
        if values.isRegularFile == true {
            result.bytes = allocatedSize(values)
            return result
        }

        guard let enumerator = FileManager.default.enumerator(
            at: url,
            includingPropertiesForKeys: keys,
            options: [],
            errorHandler: { _, _ in true }
        ) else { return result }

        while let file = enumerator.nextObject() as? URL {
            guard let values = try? file.resourceValues(forKeys: Set(keys)) else { continue }
            if let date = values.contentModificationDate,
               date > (result.latestModification ?? .distantPast) {
                result.latestModification = date
            }
            guard values.isRegularFile == true else { continue }
            result.bytes += allocatedSize(values)
        }
        return result
    }

    private static func allocatedSize(_ values: URLResourceValues) -> Int64 {
        Int64(values.totalFileAllocatedSize ?? values.fileAllocatedSize ?? 0)
    }
}
