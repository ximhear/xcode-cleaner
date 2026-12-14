import Foundation

/// 파일 시스템 기반 카테고리를 스캔한다.
struct FileCategoryScanner: Sendable {
    let locations: XcodeLocations

    @concurrent
    func scan(_ category: CleanupCategory) async -> CategoryScanResult {
        scanSync(category)
    }

    func scanSync(_ category: CleanupCategory) -> CategoryScanResult {
        switch category {
        case .derivedData:
            return childFolders(of: locations.derivedData, category: category) { url in
                Self.derivedDataInfo(url)
            }
        case .simulatorCaches:
            return childFolders(of: locations.simulatorCaches, category: category)
        case .previews:
            return childFolders(of: locations.previews, category: category)
        case .deviceSupport:
            return deviceSupport()
        case .archives:
            return archives()
        case .xcodeCaches, .swiftPMCaches, .deviceLogs, .documentationCache:
            return wholeFolder(category)
        case .simulatorRuntimes, .unavailableSimulators, .simulatorDevices:
            return CategoryScanResult(category: category, items: [])
        }
    }

    // MARK: - 카테고리별

    private func childFolders(
        of root: URL,
        category: CleanupCategory,
        describe: (URL) -> (name: String, detail: String?) = { ($0.lastPathComponent, nil) }
    ) -> CategoryScanResult {
        var result = CategoryScanResult(category: category, items: [])
        let children: [URL]
        do {
            children = try contents(of: root)
        } catch {
            if !Self.isMissing(error) { result.errors.append(error.localizedDescription) }
            return result
        }
        for child in children {
            let size = DirectorySizer.measure(child)
            let info = describe(child)
            result.items.append(CleanupItem(
                id: CleanupItem.makeID(category, child.path),
                category: category,
                name: info.name,
                detail: info.detail,
                url: child,
                sizeBytes: size.bytes,
                lastModified: size.latestModification,
                removal: .file(child)
            ))
        }
        return result
    }

    private func deviceSupport() -> CategoryScanResult {
        var result = CategoryScanResult(category: .deviceSupport, items: [])
        for (platform, root) in locations.deviceSupportRoots {
            let children: [URL]
            do {
                children = try contents(of: root)
            } catch {
                if !Self.isMissing(error) { result.errors.append(error.localizedDescription) }
                continue
            }
            for child in children {
                let size = DirectorySizer.measure(child)
                var item = CleanupItem(
                    id: CleanupItem.makeID(.deviceSupport, child.path),
                    category: .deviceSupport,
                    name: child.lastPathComponent,
                    detail: platform,
                    url: child,
                    sizeBytes: size.bytes,
                    lastModified: size.latestModification,
                    removal: .file(child)
                )
                item.groupKey = platform
                result.items.append(item)
            }
        }
        return result
    }

    private func archives() -> CategoryScanResult {
        var result = CategoryScanResult(category: .archives, items: [])
        let dateFolders: [URL]
        do {
            dateFolders = try contents(of: locations.archives)
        } catch {
            if !Self.isMissing(error) { result.errors.append(error.localizedDescription) }
            return result
        }
        for folder in dateFolders {
            let archives = (try? contents(of: folder))?.filter { $0.pathExtension == "xcarchive" } ?? []
            for archive in archives {
                let size = DirectorySizer.measure(archive)
                let info = Self.archiveInfo(archive)
                result.items.append(CleanupItem(
                    id: CleanupItem.makeID(.archives, archive.path),
                    category: .archives,
                    name: info.name,
                    detail: info.detail,
                    url: archive,
                    sizeBytes: size.bytes,
                    lastModified: info.creationDate ?? size.latestModification,
                    removal: .file(archive)
                ))
            }
        }
        return result
    }

    private func wholeFolder(_ category: CleanupCategory) -> CategoryScanResult {
        var result = CategoryScanResult(category: category, items: [])
        guard let url = locations.wholeFolder(for: category),
              FileManager.default.fileExists(atPath: url.path) else { return result }
        let size = DirectorySizer.measure(url)
        guard size.bytes > 0 else { return result }
        result.items.append(CleanupItem(
            id: CleanupItem.makeID(category, url.path),
            category: category,
            name: url.lastPathComponent,
            detail: Self.abbreviate(url.path, home: locations.home),
            url: url,
            sizeBytes: size.bytes,
            lastModified: size.latestModification,
            removal: .file(url)
        ))
        return result
    }

    // MARK: - 도우미

    private func contents(of root: URL) throws -> [URL] {
        try FileManager.default
            .contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey], options: [])
            .filter { $0.lastPathComponent != ".DS_Store" }
    }

    static func isMissing(_ error: Error) -> Bool {
        let nsError = error as NSError
        return nsError.domain == NSCocoaErrorDomain && nsError.code == NSFileReadNoSuchFileError
    }

    /// DerivedData 폴더 이름(`MyApp-abcdefgh…`)에서 프로젝트 이름과 워크스페이스 경로를 얻는다.
    static func derivedDataInfo(_ url: URL) -> (name: String, detail: String?) {
        let folder = url.lastPathComponent
        var name = folder
        if let dash = folder.lastIndex(of: "-"), folder.distance(from: dash, to: folder.endIndex) > 20 {
            name = String(folder[..<dash])
        }
        let plist = url.appending(path: "info.plist")
        var detail: String?
        if let data = try? Data(contentsOf: plist),
           let dict = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
           let workspace = dict["WorkspacePath"] as? String {
            detail = workspace
        }
        return (name, detail)
    }

    static func archiveInfo(_ url: URL) -> (name: String, detail: String?, creationDate: Date?) {
        let plist = url.appending(path: "Info.plist")
        guard let data = try? Data(contentsOf: plist),
              let dict = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        else { return (url.deletingPathExtension().lastPathComponent, nil, nil) }
        let name = dict["Name"] as? String ?? url.deletingPathExtension().lastPathComponent
        let app = dict["ApplicationProperties"] as? [String: Any]
        let version = app?["CFBundleShortVersionString"] as? String
        let build = app?["CFBundleVersion"] as? String
        let detail: String? = switch (version, build) {
        case let (v?, b?): "\(v) (\(b))"
        case let (v?, nil): v
        default: nil
        }
        return (name, detail, dict["CreationDate"] as? Date)
    }

    static func abbreviate(_ path: String, home: URL) -> String {
        let homePath = home.path
        return path.hasPrefix(homePath) ? "~" + path.dropFirst(homePath.count) : path
    }
}
