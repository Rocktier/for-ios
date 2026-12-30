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

    public init(
        id: UUID,
        name: String,
        accentId: String,
        isArchived: Bool,
        sortOrder: Int,
        updatedAt: Date
    ) {
        self.id = id
        self.name = name
        self.accentId = accentId
        self.isArchived = isArchived
        self.sortOrder = sortOrder
        self.updatedAt = updatedAt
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
        yearlyTotalSeconds: TimeInterval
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
    }
}
