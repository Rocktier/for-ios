import Foundation

/// 一个长期投入项目。targetHours 为 nil 表示纯累计模式（不设目标）。
/// goal 是用户的个人目标（why），展示在 Home 副标题；nil = 不展示。
public struct Project: Identifiable, Codable, Sendable, Equatable, Hashable {
    public let id: UUID
    public var title: String
    public var goal: String?
    public var targetHours: Double?
    public var accentKey: String
    public var sortOrder: Int
    public var isArchived: Bool
    public let createdAt: Date
    /// 最近一次真实修改时刻（用于跨设备同步的冲突裁决；老记录为 nil，回退 createdAt）。
    public var updatedAt: Date?

    public init(
        id: UUID = UUID(),
        title: String,
        goal: String? = nil,
        targetHours: Double? = nil,
        accentKey: String = "sage",
        sortOrder: Int = 0,
        isArchived: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.goal = goal
        self.targetHours = targetHours
        self.accentKey = accentKey
        self.sortOrder = sortOrder
        self.isArchived = isArchived
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

/// 单次投入记录。绝对时间戳算法不依赖前台累加：
/// accumulatedSeconds 是已完成段的总和，lastResumedAt 是当前运行段起点。
/// focus 是「今天练什么」的会话焦点（Ericsson：有目的的练习），note 是结束后的反思；
/// deepMode / plannedMinutes 记录 Deep Mode 承诺（中断判定据此进行）。
/// leftAppAt 是本次会话中**首次离开 App 的时刻**（事实字段）：
/// 中断判定以它为准，而不是拿「练没练满」去推断——UI 文案承诺的是前者。
public struct PracticeSession: Identifiable, Codable, Sendable, Equatable {
    public let id: UUID
    public let projectId: UUID
    public var startedAt: Date
    public var endedAt: Date?
    public var accumulatedSeconds: TimeInterval
    public var lastResumedAt: Date?
    public var note: String?
    public var focus: String?
    public var deepMode: Bool
    public var plannedMinutes: Int?
    public var leftAppAt: Date?
    public let createdAt: Date
    /// 最近一次真实修改时刻（用于跨设备同步的冲突裁决；老记录为 nil，回退 endedAt/lastResumedAt/startedAt）。
    public var updatedAt: Date?

    public init(
        id: UUID = UUID(),
        projectId: UUID,
        startedAt: Date = Date(),
        endedAt: Date? = nil,
        accumulatedSeconds: TimeInterval = 0,
        lastResumedAt: Date? = nil,
        note: String? = nil,
        focus: String? = nil,
        deepMode: Bool = false,
        plannedMinutes: Int? = nil,
        leftAppAt: Date? = nil,
        createdAt: Date = Date(),
        updatedAt: Date? = nil
    ) {
        self.id = id
        self.projectId = projectId
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.accumulatedSeconds = accumulatedSeconds
        self.lastResumedAt = lastResumedAt
        self.note = note
        self.focus = focus
        self.deepMode = deepMode
        self.plannedMinutes = plannedMinutes
        self.leftAppAt = leftAppAt
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
