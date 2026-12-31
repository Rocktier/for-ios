import Foundation

/// Apple Watch ↔ iPhone 同步载体（WATCH-SPEC §4.1）。
///
/// 三通道共用：
/// - `updateApplicationContext` 推整份 `WatchSyncSnapshot`（覆盖式最新态，< 64KB）；
/// - `transferUserInfo` 推单条会话 `WatchSyncSessionDTO`（含删除 tombstone）；
/// - `sendMessage` 实时推单条会话 / 控制事件。
///
/// 全部为纯值类型：无 UIKit / WatchConnectivity 依赖，CoreTests 可直接构造与序列化。
public struct WatchSyncProjectDTO: Codable, Sendable, Equatable {
    public let id: UUID
    public let name: String
    public let accentId: String
    public let isArchived: Bool
    public let sortOrder: Int
    public let updatedAt: Date
    /// 项目历史累计秒数（手表端据此展示完整项目统计，不被 30 天窗口截断）。
    public let totalSeconds: TimeInterval

    public init(
        id: UUID,
        name: String,
        accentId: String,
        isArchived: Bool,
        sortOrder: Int,
        updatedAt: Date,
        totalSeconds: TimeInterval = 0
    ) {
        self.id = id
        self.name = name
        self.accentId = accentId
        self.isArchived = isArchived
        self.sortOrder = sortOrder
        self.updatedAt = updatedAt
        self.totalSeconds = totalSeconds
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, accentId, isArchived, sortOrder, updatedAt, totalSeconds
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        accentId = try container.decode(String.self, forKey: .accentId)
        isArchived = try container.decode(Bool.self, forKey: .isArchived)
        sortOrder = try container.decode(Int.self, forKey: .sortOrder)
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
        totalSeconds = try container.decodeIfPresent(TimeInterval.self, forKey: .totalSeconds) ?? 0
    }
}

public struct WatchSyncSessionDTO: Codable, Sendable, Equatable {
    public let id: UUID
    public let projectId: UUID
    public let startedAt: Date
    public let endedAt: Date?
    public let pausedAt: Date?
    public let pausedDuration: TimeInterval
    public let isDeepMode: Bool
    public let targetDuration: TimeInterval?
    public let focusNote: String?
    public let updatedAt: Date
    /// Tombstone：删除后仍保留一条带更新时间的记录，防止离线另一端把会话复活。
    public let isDeleted: Bool

    public init(
        id: UUID,
        projectId: UUID,
        startedAt: Date,
        endedAt: Date? = nil,
        pausedAt: Date? = nil,
        pausedDuration: TimeInterval = 0,
        isDeepMode: Bool = false,
        targetDuration: TimeInterval? = nil,
        focusNote: String? = nil,
        updatedAt: Date,
        isDeleted: Bool = false
    ) {
        self.id = id
        self.projectId = projectId
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.pausedAt = pausedAt
        self.pausedDuration = pausedDuration
        self.isDeepMode = isDeepMode
        self.targetDuration = targetDuration
        self.focusNote = focusNote
        self.updatedAt = updatedAt
        self.isDeleted = isDeleted
    }

    /// 仍在进行、且未被删除的会话。
    public var isOpenAndAlive: Bool {
        !isDeleted && endedAt == nil
    }
}

public struct WatchSyncSnapshot: Codable, Sendable, Equatable {
    public static let currentSchemaVersion = 1

    public let schemaVersion: Int
    public let generatedAt: Date
    public let selectedProjectId: UUID?
    public let themeId: String
    public let isProUnlocked: Bool
    public let projects: [WatchSyncProjectDTO]
    public let activeSession: WatchSyncSessionDTO?
    public let recentSessions: [WatchSyncSessionDTO]
    public let yearlyActiveDays: Int
    public let yearlyTotalSeconds: TimeInterval
    /// 当年 1 月 1 日起逐日专注分钟数（索引 0 = 元旦），Pro 端据此渲染完整年轮；
    /// 老版本负载缺省为空数组，解码不失败。
    public let yearlyDailyMinutes: [Int]

    public init(
        schemaVersion: Int = WatchSyncSnapshot.currentSchemaVersion,
        generatedAt: Date,
        selectedProjectId: UUID? = nil,
        themeId: String,
        isProUnlocked: Bool,
        projects: [WatchSyncProjectDTO],
        activeSession: WatchSyncSessionDTO? = nil,
        recentSessions: [WatchSyncSessionDTO],
        yearlyActiveDays: Int,
        yearlyTotalSeconds: TimeInterval,
        yearlyDailyMinutes: [Int] = []
    ) {
        self.schemaVersion = schemaVersion
        self.generatedAt = generatedAt
        self.selectedProjectId = selectedProjectId
        self.themeId = themeId
        self.isProUnlocked = isProUnlocked
        self.projects = projects
        self.activeSession = activeSession
        self.recentSessions = recentSessions
        self.yearlyActiveDays = yearlyActiveDays
        self.yearlyTotalSeconds = yearlyTotalSeconds
        self.yearlyDailyMinutes = yearlyDailyMinutes
    }

    private enum CodingKeys: String, CodingKey {
        case schemaVersion, generatedAt, selectedProjectId, themeId, isProUnlocked
        case projects, activeSession, recentSessions, yearlyActiveDays, yearlyTotalSeconds
        case yearlyDailyMinutes
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion)
            ?? WatchSyncSnapshot.currentSchemaVersion
        generatedAt = try container.decode(Date.self, forKey: .generatedAt)
        selectedProjectId = try container.decodeIfPresent(UUID.self, forKey: .selectedProjectId)
        themeId = try container.decode(String.self, forKey: .themeId)
        isProUnlocked = try container.decode(Bool.self, forKey: .isProUnlocked)
        projects = try container.decode([WatchSyncProjectDTO].self, forKey: .projects)
        activeSession = try container.decodeIfPresent(WatchSyncSessionDTO.self, forKey: .activeSession)
        recentSessions = try container.decode([WatchSyncSessionDTO].self, forKey: .recentSessions)
        yearlyActiveDays = try container.decode(Int.self, forKey: .yearlyActiveDays)
        yearlyTotalSeconds = try container.decode(TimeInterval.self, forKey: .yearlyTotalSeconds)
        yearlyDailyMinutes = try container.decodeIfPresent([Int].self, forKey: .yearlyDailyMinutes) ?? []
    }
}
