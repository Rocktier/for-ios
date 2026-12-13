import AppIntents
import WidgetKit
import DeeplogCore
import DeeplogData

/// Shortcuts / Siri / 桌面组件 / 控制中心共用的 intent。
///
/// **为什么这个文件在 `Sources/DeeplogShared/`**：交互式 Widget（原地 Start / Pause）
/// 与 ControlWidget 的按钮都在**扩展进程**里执行 intent，扩展必须编译同一份
/// `AppIntent` 定义。而 intent 一旦脱离 App 生命周期独立执行，就没有 `AppModel`
/// 可用，只能自己开一条通往同一个 store 的仓库——所以 `Persistence.swift` 与
/// `Formatters.swift` 也一起挪进了共享目录。
///
/// 继 1.3 把 store 迁进 App Group（`Persistence.location(for:)` 优先
/// `.shared(destination:)`）之后，扩展进程拿到的才是同一份记录；在此之前扩展
/// 会开自己那个空库，写进去的会话 App 永远看不见。
///
/// 写操作后一律 `WidgetCenter.reloadAllTimelines()`，让桌面组件立刻反映新状态。

/// Intent 共享仓库（懒加载单例；ModelContainer 线程安全）。
///
/// `internal` 而不是 `private`：单元测试要断言「这条路径用的是共享位置而不是旧位置」。
enum IntentStore {
    static let container = Persistence.makeContainer()
    static let repository = SwiftDataRepository(modelContainer: container)
}

struct DeeplogProjectEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Practice project"
    static let defaultQuery = DeeplogProjectQuery()

    var id: UUID
    var title: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(title)")
    }

    init(id: UUID, title: String) {
        self.id = id
        self.title = title
    }

    init(_ project: Project) {
        id = project.id
        title = project.title
    }
}

struct DeeplogProjectQuery: EntityQuery {
    func entities(for identifiers: [UUID]) async throws -> [DeeplogProjectEntity] {
        let projects = try await IntentStore.repository.allProjects()
        let ids = Set(identifiers)
        return projects.filter { ids.contains($0.id) }.map(DeeplogProjectEntity.init)
    }

    func suggestedEntities() async throws -> [DeeplogProjectEntity] {
        try await IntentStore.repository.allProjects()
            .filter { !$0.isArchived }
            .sorted { ($0.sortOrder, $0.createdAt) < ($1.sortOrder, $1.createdAt) }
            .prefix(8)
            .map(DeeplogProjectEntity.init)
    }

    func defaultResult() async throws -> DeeplogProjectEntity? {
        try await suggestedEntities().first
    }
}

/// 开始练习：暂停既有运行会话（全局最多一个），为新项目开新会话。
struct StartPracticeIntent: AppIntent {
    static let title: LocalizedStringResource = "Start practice"
    static let description = IntentDescription(
        "Start a practice session for a project. Any running session is paused."
    )

    @Parameter(title: "Project", default: nil)
    var project: DeeplogProjectEntity?

    @Parameter(title: "Focus", default: nil, requestValueDialog: "What will you focus on in this session?")
    var focus: String?

    static var parameterSummary: some ParameterSummary {
        Summary("Start \(\.$project) on \(\.$focus)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let now = Date()
        let sessions = try await IntentStore.repository.allSessions()
        // 暂停所有运行中的会话（正常情况最多一个）
        for var running in sessions where running.lastResumedAt != nil {
            TimerEngine.pause(&running, at: now)
            try await IntentStore.repository.save(session: running)
        }
        // 目标项目：参数优先，否则第一个活跃项目
        let projects = try await IntentStore.repository.allProjects()
            .filter { !$0.isArchived }
            .sorted { ($0.sortOrder, $0.createdAt) < ($1.sortOrder, $1.createdAt) }
        guard let project = project.flatMap(({ p in projects.first(where: { $0.id == p.id }) })) ?? projects.first else {
            return .result(dialog: "No practice project yet. Create one in Deeplog first.")
        }
        let trimmed = focus?.trimmingCharacters(in: .whitespacesAndNewlines)
        let session = PracticeSession(
            projectId: project.id,
            startedAt: now,
            accumulatedSeconds: 0,
            lastResumedAt: now,
            focus: (trimmed?.isEmpty ?? true) ? nil : trimmed
        )
        try await IntentStore.repository.save(session: session)
        WidgetCenter.shared.reloadAllTimelines()
        let today = try Self.todayHours(sessions: try await IntentStore.repository.allSessions(), at: now)
        return .result(dialog: "Started \(project.title). \(Format.naturalDuration(hours: today)) logged today.")
    }

    static func todayHours(sessions: [PracticeSession], at now: Date) throws -> Double {
        let cal = Calendar.current
        return sessions
            .filter { cal.isDate($0.startedAt, inSameDayAs: now) }
            .reduce(0) { $0 + TimerEngine.totalSeconds(of: $1, at: now) } / 3600
    }
}

/// 结束会话：结束当前运行会话（等同 End sheet 的 Save，无备注）。
struct FinishSessionIntent: AppIntent {
    static let title: LocalizedStringResource = "Finish session"
    static let description = IntentDescription(
        "End the running practice session and save it to your log."
    )

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let now = Date()
        let sessions = try await IntentStore.repository.allSessions()
        guard var running = sessions.first(where: { $0.lastResumedAt != nil }) else {
            return .result(dialog: "No session is running right now.")
        }
        TimerEngine.end(&running, at: now)
        try await IntentStore.repository.save(session: running)
        WidgetCenter.shared.reloadAllTimelines()
        return .result(dialog: "Session saved — \(Format.shortDuration(running.accumulatedSeconds)).")
    }
}

/// 今日投入查询。
struct PracticeTodayIntent: AppIntent {
    static let title: LocalizedStringResource = "Practice today"
    static let description = IntentDescription(
        "How much practice you have logged today."
    )

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let now = Date()
        let sessions = try await IntentStore.repository.allSessions()
        let hours = try StartPracticeIntent.todayHours(sessions: sessions, at: now)
        return .result(dialog: "\(Format.naturalDuration(hours: hours)) logged today.")
    }
}

/// 暂停：只暂停运行中的会话，不新开一条。
///
/// 与 `StartPracticeIntent` 分开是有意的——组件上的「Pause」若复用 Start 的语义，
/// 用户会得到「暂停旧的 + 立刻开一条新的」这种自相矛盾的结果。
struct PauseSessionIntent: AppIntent {
    static let title: LocalizedStringResource = "Pause practice"
    static let description = IntentDescription(
        "Pause the running practice session without starting a new one."
    )

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let now = Date()
        let sessions = try await IntentStore.repository.allSessions()
        guard var running = sessions.first(where: { $0.lastResumedAt != nil }) else {
            return .result(dialog: "No session is running right now.")
        }
        TimerEngine.pause(&running, at: now)
        try await IntentStore.repository.save(session: running)
        WidgetCenter.shared.reloadAllTimelines()
        // 文案只用已有格式化，不引入新词条：intent 的对话是 String 直出，
        // 新 key 不进目录就会静默回落英文，反而不如报个数。
        return .result(dialog: "Paused at \(Format.clock(running.accumulatedSeconds)).")
    }
}

/// Siri / 快捷指令短语注册在 App target：见 `Sources/DeeplogApp/DeeplogShortcuts.swift`。
/// 那件事属于 App，不属于扩展。

