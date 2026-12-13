import Foundation
import DeeplogCore

/// 全量备份的版本化信封（1.4 数据主权）。
///
/// 设计取舍：
/// - **一份文件带全部事实源**（项目 + 会话），其余统计都是派生的，不进备份。
/// - **带格式名与版本号**：以后加字段，老 App 要能明确拒绝，而不是静默丢数据。
/// - **ISO 8601 日期**：JSON 默认的时间戳格式跨机器/跨时区不可读，也不便于用户自检。
public struct BackupDocument: Codable, Sendable, Equatable {
    public static let formatIdentifier = "deeplog-backup"
    public static let currentVersion = 1

    public var format: String
    public var version: Int
    public var exportedAt: Date
    public var projects: [Project]
    public var sessions: [PracticeSession]

    public init(
        format: String = BackupDocument.formatIdentifier,
        version: Int = BackupDocument.currentVersion,
        exportedAt: Date,
        projects: [Project],
        sessions: [PracticeSession]
    ) {
        self.format = format
        self.version = version
        self.exportedAt = exportedAt
        self.projects = projects
        self.sessions = sessions
    }
}

public enum BackupError: LocalizedError, Equatable {
    case notADeeplogBackup
    case unsupportedVersion(found: Int, supported: Int)

    public var errorDescription: String? {
        switch self {
        case .notADeeplogBackup:
            return String(localized: "This file is not a Deeplog backup.")
        case .unsupportedVersion(let found, let supported):
            return String(
                localized: "This backup was made by a newer Deeplog (format \(found), this build reads up to \(supported)). Update the app first."
            )
        }
    }
}

public enum BackupCodec {
    private static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return encoder
    }

    private static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    public static func encode(
        projects: [Project],
        sessions: [PracticeSession],
        exportedAt: Date
    ) throws -> Data {
        let document = BackupDocument(
            exportedAt: exportedAt,
            projects: projects,
            sessions: sessions
        )
        return try encoder().encode(document)
    }

    /// 解码并校验格式与版本。**版本高于本 App 时必须报错**：
    /// 静默跳过未知字段，等于让用户在恢复之后才发现记录少了一截。
    public static func decode(_ data: Data) throws -> BackupDocument {
        let document: BackupDocument
        do {
            document = try decoder().decode(BackupDocument.self, from: data)
        } catch {
            throw BackupError.notADeeplogBackup
        }
        guard document.format == BackupDocument.formatIdentifier else {
            throw BackupError.notADeeplogBackup
        }
        guard document.version <= BackupDocument.currentVersion else {
            throw BackupError.unsupportedVersion(
                found: document.version,
                supported: BackupDocument.currentVersion
            )
        }
        return document
    }
}

/// 恢复计划：**只补本地没有的 id**，绝不覆盖已有记录。
///
/// 这是一个数据主权功能，不是同步功能。本地是用户此刻的事实，
/// 备份是过去某刻的副本；合并时让副本去覆盖事实，等于用旧账改新账。
/// 需要「整库替换」是另一种破坏性操作，将来单独做，并且要二次确认。
public struct BackupMergePlan: Sendable, Equatable {
    public let projectsToAdd: [Project]
    public let sessionsToAdd: [PracticeSession]
    public let skippedProjects: Int
    public let skippedSessions: Int

    public init(
        projectsToAdd: [Project],
        sessionsToAdd: [PracticeSession],
        skippedProjects: Int,
        skippedSessions: Int
    ) {
        self.projectsToAdd = projectsToAdd
        self.sessionsToAdd = sessionsToAdd
        self.skippedProjects = skippedProjects
        self.skippedSessions = skippedSessions
    }

    public var isEmpty: Bool {
        projectsToAdd.isEmpty && sessionsToAdd.isEmpty
    }
}

public enum BackupMerge {
    /// 计算合并计划。输入顺序不影响结果：输出按项目排序键、会话开始时刻稳定排序。
    public static func plan(
        document: BackupDocument,
        localProjects: [Project],
        localSessions: [PracticeSession]
    ) -> BackupMergePlan {
        let localProjectIds = Set(localProjects.map(\.id))
        let localSessionIds = Set(localSessions.map(\.id))

        let newProjects = document.projects
            .filter { !localProjectIds.contains($0.id) }
            .sorted { ($0.sortOrder, $0.createdAt) < ($1.sortOrder, $1.createdAt) }
        let newSessions = document.sessions
            .filter { !localSessionIds.contains($0.id) }
            .sorted { $0.startedAt < $1.startedAt }

        return BackupMergePlan(
            projectsToAdd: newProjects,
            sessionsToAdd: newSessions,
            skippedProjects: document.projects.count - newProjects.count,
            skippedSessions: document.sessions.count - newSessions.count
        )
    }
}
