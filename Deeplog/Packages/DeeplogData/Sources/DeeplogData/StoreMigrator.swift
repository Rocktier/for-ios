import Foundation

/// 把 SwiftData store 从 App 容器搬到 App Group 目录（1.3 交互式 Widget 的前置）。
///
/// 为什么需要：桌面组件里的 `Button(intent:)` 在**扩展进程**执行，扩展看不到 App 容器。
/// 两个进程要读写同一份记录，store 就必须落在共享的 App Group 目录里。
///
/// 迁移原则（改之前先读）：
/// - **复制 + 原子 rename，绝不先删源**：中途断电最坏只是留下临时文件，原库仍完整。
/// - **幂等**：目标已在就是成功，重复启动不会越迁越乱。
/// - **源文件改名保留**（`*.pre-migration-<ts>`），回滚靠人改回来，不写自动化删除。
/// - 只搬位置，不动 schema：表结构一致才敢这么干。
public enum StoreMigrationOutcome: Equatable {
    /// 目标库已存在，什么都不做。
    case alreadyMigrated
    /// 源库不存在（新装用户）。
    case nothingToMigrate
    /// 已迁移；`backupURL` 是保留的旧库位置（改名失败时为 nil，但目标库已就绪）。
    case migrated(backupURL: URL?)
}

public enum StoreMigrationError: LocalizedError, Equatable {
    case copyFailed(String)

    public var errorDescription: String? {
        switch self {
        case .copyFailed(let detail):
            return "Could not move the practice log to the shared container: \(detail)"
        }
    }
}

public enum StoreMigrator {
    /// SQLite 的三个文件：主库与 WAL / SHM 旁路文件。
    /// 少复制一个 `-wal`，用户最近几条记录就凭空消失。
    static let sidecarSuffixes = ["-wal", "-shm"]

    public static func migrateIfNeeded(
        source: URL,
        destination: URL,
        fileManager: FileManager = .default,
        now: Date = Date()
    ) throws -> StoreMigrationOutcome {
        // 1. 目标已存在 → 已迁移（幂等）。不比对大小：存在即认为上次搬完了。
        if fileManager.fileExists(atPath: destination.path) {
            return .alreadyMigrated
        }
        // 2. 没有源库 → 新装用户，没什么可搬
        guard fileManager.fileExists(atPath: source.path) else {
            return .nothingToMigrate
        }

        let directory = destination.deletingLastPathComponent()
        let tempMain = directory.appendingPathComponent(destination.lastPathComponent + ".migrating")
        let existingSidecars = sidecars(of: source).filter { fileManager.fileExists(atPath: $0.path) }

        do {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
            try? fileManager.removeItem(at: tempMain)
            for url in existingSidecars {
                try? fileManager.removeItem(at: sidecarTemp(for: url, tempMain: tempMain))
            }

            // 3. 先复制到临时名（主库 + 存在的旁路文件）
            try fileManager.copyItem(at: source, to: tempMain)
            for url in existingSidecars {
                try fileManager.copyItem(at: url, to: sidecarTemp(for: url, tempMain: tempMain))
            }

            // 4. 旁路文件先就位，主库最后 rename：主库出现的那一刻，读者看到的就是完整一组文件。
            for url in existingSidecars {
                let suffix = String(url.path.dropFirst(source.path.count))
                let finalURL = URL(fileURLWithPath: destination.path + suffix)
                try? fileManager.removeItem(at: finalURL)
                try fileManager.moveItem(at: sidecarTemp(for: url, tempMain: tempMain), to: finalURL)
            }
            try fileManager.moveItem(at: tempMain, to: destination)
        } catch {
            // 失败时清掉临时文件；源库一个字节都没动过
            try? fileManager.removeItem(at: tempMain)
            for url in existingSidecars {
                try? fileManager.removeItem(at: sidecarTemp(for: url, tempMain: tempMain))
            }
            throw StoreMigrationError.copyFailed(error.localizedDescription)
        }

        // 5. 旧文件逐个改名保留，供人工回滚。改名失败不致命：目标库已就绪，
        //    残留的旧库不会再被新代码读到（新代码只开 destination）。
        let stamp = Int(now.timeIntervalSince1970)
        var backupURL: URL?
        for url in ([source] + sidecars(of: source)).filter({ fileManager.fileExists(atPath: $0.path) }) {
            let backup = url.deletingLastPathComponent()
                .appendingPathComponent("\(url.lastPathComponent).pre-migration-\(stamp)")
            if (try? fileManager.moveItem(at: url, to: backup)) != nil {
                if url == source { backupURL = backup }
            }
        }

        return .migrated(backupURL: backupURL)
    }

    /// 旁路文件的路径（`<store>-wal` / `<store>-shm`），存在性由调用方判断。
    static func sidecars(of store: URL) -> [URL] {
        sidecarSuffixes.map { URL(fileURLWithPath: store.path + $0) }
    }

    /// 旁路文件的临时名：`<主库临时名><-wal>`，与主库同一组。
    private static func sidecarTemp(for url: URL, tempMain: URL) -> URL {
        let suffix = url.lastPathComponent.contains("-wal") ? "-wal" : "-shm"
        return URL(fileURLWithPath: tempMain.path + suffix)
    }
}
