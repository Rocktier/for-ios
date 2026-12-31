import Foundation
import Observation
import WidgetKit
import DeeplogCore
import DeeplogData

/// 应用级状态容器（轻量 MVVM）。
/// 数据操作全部走 Repository；展示值一律由 DeeplogCore 聚合层实时计算，不冗余存储。
/// 计时真相来自绝对时间戳：`now` 只用于 UI 刷新显示，状态转移一律用当下 Date()。
@MainActor
@Observable
final class AppModel {
    // MARK: - State

    private(set) var projects: [Project] = []
    private(set) var sessions: [PracticeSession] = []
    /// UI 每秒刷新用的显示时刻（ticker 写入）。
    private(set) var now: Date = Date()
    /// 最近一次持久化错误（视图据此弹提示）。nil = 一切正常。
    private(set) var lastError: String?
    /// 刚完成的 Deep Mode（到点自动收尾后保留一次，供完成态界面展示）。
    /// 只是展示状态，不参与统计；离开 App 或用户点 Done 时清空。
    private(set) var justCompletedDeepMode: PracticeSession?
    /// 刚跨过的里程碑（10 / 25 / 50 / 100… 小时）。
    /// 同样只是一次性展示状态：出现一次、不沉淀成成就墙。开始下一次会话即清空。
    private(set) var justReachedMilestone: MilestoneHit?

    /// 付费墙弹出语境（视图据此呈现差异化首屏）。enum + Identifiable 便于 sheet(item:)。
    enum PaywallContext: String, Identifiable {
        case dayZero
        case createProject
        case fullHistory
        case annualRing
        case export
        case soundscape
        var id: String { rawValue }
    }
    var paywallContext: PaywallContext?
    /// 索评触发计数：由 ReviewGate 递增，ContentView 通过 `@Environment(\.requestReview)` 响应。
    private(set) var reviewRequestTick = 0
    /// 外部入口（桌面小组件的「Start」深链）请求打开计时页。
    /// HomeView 消费一次后置回 false，避免重复弹出。
    var wantsTimerPresented = false

    /// 根 TabView 的当前页（深链 `deeplog://annual` 可直达 Insights 的年轮）。
    enum AppTab: Hashable {
        case home
        case projects
        case insights
    }
    var selectedTab: AppTab = .home

    /// 根层计时覆盖是否**正在展开**（Card 4：不再用 `fullScreenCover`）。
    ///
    /// 为什么这个状态在模型里而不是 Home 的 `@State`：覆盖层必须画在 TabView **之上**
    /// 才压得住 tab bar，而 TabView 之上只有 `ContentView`——它读不到某个 tab 的局部状态。
    ///
    /// 与 `wantsTimerPresented` 的分工：那个是外部入口的一次性「请求」，由 Home 消费；
    /// 这个是「当前是否展开」，谁都可以读写（Home 的按钮置 true，计时页的返回置 false）。
    var isTimerPresented = false

    // MARK: - Dependencies

    /// 付费状态来源（App 入口注入；nil 时默认解锁，方便纯本地开发）。
    var store: StoreManager?
    private let projectRepository: any ProjectRepository
    private let sessionRepository: any SessionRepository
    private var ticker: Task<Void, Never>?
    /// Deep Mode / 会话的锁屏与灵动岛（ActivityKit；增强能力，失败静默）。
    private let liveActivity = LiveActivityController()
    /// Deep Mode 到点提醒（本地通知；权限被拒时静默跳过）。
    private let notifier = DeepModeNotifier()

    init(
        projectRepository: any ProjectRepository,
        sessionRepository: any SessionRepository
    ) {
        self.projectRepository = projectRepository
        self.sessionRepository = sessionRepository
    }

    var isUnlocked: Bool { store?.isUnlocked ?? true }

    /// 本次启动是否退回了兜底内存库（磁盘库打不开时）。
    /// 为 true 时保存「成功」只落在内存：界面必须明确告知退出即丢，
    /// 不能让用户以为记录已经持久化。
    var isUsingEphemeralStore: Bool { Persistence.fellBackToInMemory }

    /// 当前档位的功能裁剪。
    var limits: PlanLimits { isUnlocked ? .paid : .free }

    // MARK: - Lifecycle

    /// 启动 / 回到前台时调用：全量加载并刷新 now。
    /// 正在运行的会话（lastResumedAt != nil）无需特殊处理，
    /// 展示层用新的 now 求值即自动还原真实时长。
    /// 但 Deep Mode 有承诺时刻：越过承诺时刻的会话在加载后立刻按承诺时刻收尾。
    func load() async {
        await reloadFromStore()
        now = Date()
        autoFinishDeepModeIfNeeded()
        syncSoundDeadline()
        syncFlowDrift()
        syncTicker()
        updateWidgetSnapshot()
    }

    /// 回到前台：先与库对齐，再看承诺时刻、起 ticker。
    ///
    /// **为什么必须重读**：交互式 Widget 与控制中心的 intent 在**扩展进程**里写库
    /// （Card 3，`Sources/DeeplogShared/AppIntents.swift`）。App 挂起期间内存里的
    /// `sessions` / `projects` 不会自己更新——不重读就会出现「桌面点了开练，
    /// 切回 App 却什么都没发生」。全量读一页在这个数据量级（数年 ≈ 数千行）是安全的。
    func handleForeground() async {
        await reloadFromStore()
        now = Date()
        autoFinishDeepModeIfNeeded()
        syncSoundDeadline()
        syncFlowDrift()
        syncTicker()
        updateWidgetSnapshot()
    }

    /// 全量重读。失败只记错误，不把已有内存数据清空（界面宁可旧一点，也别突然空）。
    private func reloadFromStore() async {
        do {
            projects = try await projectRepository.allProjects()
            sessions = try await sessionRepository.allSessions()
        } catch {
            setLastError(error, context: String(localized: "loading your data"))
        }
    }

    func handleBackground() {
        // 环境音进后台：锁屏/切走后继续播放（UIBackgroundModes audio + .playback），
        // 不再在这里强停；只有会话结束/暂停/手动关声才淡出停止。
        // Deep Mode 运行中离开 App：记下事实（中断判定的依据）。计时本身继续走。
        markLeftAppIfNeeded()
        // 到点渐弱/停声/提示音由引擎自己的后台任务接管，前台 ticker 可以安心停掉。
        syncSoundDeadline()
        // 后台无 UI 可刷新，停掉 ticker；计时靠绝对时间戳，回前台自动还原。
        ticker?.cancel()
        ticker = nil
        // 完成态只在本次前台生命周期内展示，离开后不再顶到计时页
        justCompletedDeepMode = nil
    }

    // MARK: - Derived data

    var activeProjects: [Project] {
        projects
            .filter { !$0.isArchived }
            .sorted { ($0.sortOrder, $0.createdAt) < ($1.sortOrder, $1.createdAt) }
    }

    var archivedProjects: [Project] {
        projects.filter { $0.isArchived }
    }

    /// 唯一运行中的会话（startTimer 保证全局最多一个）。
    var runningSession: PracticeSession? {
        sessions.first { $0.lastResumedAt != nil }
    }

    /// 打开但暂停中的会话（可恢复）。
    var openPausedSession: PracticeSession? {
        sessions.first { $0.endedAt == nil && $0.lastResumedAt == nil }
    }

    /// 运行中或暂停中的当前未结束会话（全局同时最多一个）。
    var activeSession: PracticeSession? {
        runningSession ?? openPausedSession
    }

    /// Home 页的当前项目：正在计时或暂停中的项目优先，其次用户手动切换的项目，否则最近有动态或排序第一（R1Q7）。
    var preferredProjectId: UUID? {
        didSet {
            if oldValue != preferredProjectId { pushWatchSnapshot() }
        }
    }

    var currentProject: Project? {
        if let active = activeSession,
           let p = projects.first(where: { $0.id == active.projectId }) {
            return p
        }
        if let preferredId = preferredProjectId,
           let p = activeProjects.first(where: { $0.id == preferredId }) {
            return p
        }
        if let recent = recentSession,
           let p = projects.first(where: { $0.id == recent.projectId }) {
            return p
        }
        return activeProjects.first
    }

    func totalHours(of project: Project) -> Double {
        Aggregation.totalHours(of: project.id, in: sessions, at: now)
    }

    /// 今日投入。传 project 时只算该项目——Home 的环、标题、统计必须同一口径。
    func todayHours(of project: Project? = nil) -> Double {
        let cal = Calendar.current
        let start = cal.startOfDay(for: now)
        let end = cal.date(byAdding: .day, value: 1, to: start)!
        return Aggregation.hours(from: start, to: end, of: project?.id, in: sessions, at: now)
    }

    func weekHours(of project: Project? = nil) -> Double {
        let cal = Calendar.current
        let start = cal.dateInterval(of: .weekOfYear, for: now)?.start ?? cal.startOfDay(for: now)
        let end = cal.date(byAdding: .weekOfYear, value: 1, to: start)!
        return Aggregation.hours(from: start, to: end, of: project?.id, in: sessions, at: now)
    }

    /// 热力图数据。免费版窗口钳制为 30 天。
    func heatmap(days: Int) -> [Date: TimeInterval] {
        let freeDays = PlanLimits.free.heatmapDays ?? days
        let window = isUnlocked ? days : min(days, freeDays)
        return Aggregation.heatmap(sessions: sessions, days: window, calendar: .current, now: now)
    }

    /// 付费墙模糊预览专用：绕开免费 30 天钳制，展示解锁后能看到的自己全年数据。
    func heatmapPreview(days: Int) -> [Date: TimeInterval] {
        Aggregation.heatmap(sessions: sessions, days: days, calendar: .current, now: now)
    }

    /// 免费版热力图被钳掉的格数（画成锁格用），付费为 0。
    /// 数字跟上面那个闸门同源，免得两处各写一个 30。
    var lockedHeatmapDays: Int {
        guard !isUnlocked else { return 0 }
        return max(0, 365 - (PlanLimits.free.heatmapDays ?? 365))
    }

    /// 免费版 Insights 的展示窗口：与热力图同源 30 天；付费为 nil = 全史。
    var insightsWindowDays: Int? {
        isUnlocked ? nil : (PlanLimits.free.heatmapDays ?? 30)
    }

    /// Insights 上所有数字共用的会话集（按权益窗口截取）。
    var insightsSessions: [PracticeSession] {
        Aggregation.windowedSessions(forLast: insightsWindowDays, from: sessions, calendar: .current, now: now)
    }

    /// 项目时间占比（按权益窗口）。
    func distribution() -> [UUID: Double] {
        Aggregation.distribution(sessions: insightsSessions, at: now)
    }

    /// 某项目最近的会话（新在前）。免费版历史窗口钳制。
    func sessions(of project: Project, limit: Int? = nil) -> [PracticeSession] {
        var list = sessions.filter { $0.projectId == project.id }
        if !isUnlocked, let days = PlanLimits.free.historyDays {
            let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: Date())!
            list = list.filter { ($0.endedAt ?? $0.startedAt) >= cutoff }
        }
        if let limit { list = Array(list.prefix(limit)) }
        return list
    }

    /// 最近一次已结束的会话（Home「Last」行）。
    var recentSession: PracticeSession? {
        sessions.first { $0.endedAt != nil }
    }

    /// 活跃天数（按权益窗口）：与 Insights 的总览同口径。
    func activeDays() -> Int {
        Aggregation.activeDays(sessions: insightsSessions, calendar: .current, now: now)
    }

    /// 最近 `days` 天里有投入的自然日数（账本口径：只数天数，不要求连续，不显示断签）。
    func practicedDays(inLast days: Int) -> Int {
        Aggregation.practicedDays(
            sessions: sessions,
            days: days,
            calendar: .current,
            now: now
        )
    }

    /// 当月账本快照（月度回顾用，按权益窗口）。
    func monthlyReview() -> MonthlyReview {
        Aggregation.monthlyReview(sessions: insightsSessions, calendar: .current, now: now)
    }

    /// 本月至今 vs 上月同期（同期 = 同样的已过去时长，不是同一天号）。
    func monthToDate() -> MonthComparison {
        Aggregation.monthToDate(sessions: sessions, calendar: .current, now: now)
    }

    /// 各项目累计小时数，给分布行显示绝对值（按权益窗口）。
    func hoursByProject() -> [UUID: Double] {
        Aggregation.hoursByProject(sessions: insightsSessions, at: now)
    }

    /// 节律画像的窗口：付费版看近 90 天（近期节律比一整年前的习惯有用），免费版跟着 30 天粒度走。
    var cadenceWindowDays: Int {
        isUnlocked ? 90 : (PlanLimits.free.heatmapDays ?? 30)
    }

    /// 最稳投入时段；没有数据时为 nil，界面据此不编造。
    func dominantTimeOfDay() -> TimeOfDay? {
        Aggregation.dominantTimeOfDay(
            sessions: sessions,
            days: cadenceWindowDays,
            calendar: .current,
            now: now
        )
    }

    /// 近 N 天 Deep Mode 承诺兑现账（只数账，不打分）。
    func deepModeCommitment() -> DeepModeCommitment {
        Aggregation.deepModeCommitment(
            sessions: sessions,
            days: cadenceWindowDays,
            calendar: .current,
            now: now
        )
    }

    /// 诚实证据卡（Master Receipt）数据：总时长 / Deep Mode 次数 / 未中断占比 /
    /// 最长单次 / 距 100h 与 1,000h 的差值。全部由会话实时聚合。
    func evidenceCard() -> EvidenceCard {
        Aggregation.evidenceCard(sessions: sessions, at: now)
    }

    /// 与 Insights 顶部 30 天窗口同口径的证据卡数据（免费版不再同屏出现两套总时长）。
    func insightsEvidenceCard() -> EvidenceCard {
        Aggregation.evidenceCard(sessions: insightsSessions, at: now)
    }

    /// 零摩擦续练的最近 Focus 建议项（含累计时长与上一次反思，用于计时页与 Deep Mode Sheet）。
    struct FocusSuggestion: Identifiable, Equatable {
        var id: String { title.lowercased() }
        let title: String
        let totalSeconds: TimeInterval
        let sessionCount: Int
        let lastReflection: String?
    }

    /// 某项目最近的 Focus 建议（最多 `limit` 条，按最近练习倒序）。
    func recentFocusSuggestions(for project: Project, limit: Int = 3) -> [FocusSuggestion] {
        Aggregation.focusSeries(for: project.id, in: sessions, at: now)
            .prefix(max(0, limit))
            .map { point in
                FocusSuggestion(
                    title: point.focus,
                    totalSeconds: point.totalHours * 3600,
                    sessionCount: point.sessionCount,
                    lastReflection: point.latestNote
                )
            }
    }

    /// 某项目的刻意练习档案本（Dossier 视图）。
    func focusSeries(for project: Project) -> [FocusSeriesPoint] {
        Aggregation.focusSeries(for: project.id, in: sessions, at: now)
    }

    /// 四时段专注深度与 Deep Mode 兑现率（Insights 黄金象限）。
    func timeOfDayDepth() -> [TimeOfDay: TimeOfDayDepth] {
        Aggregation.timeOfDayDepth(
            sessions: sessions,
            days: cadenceWindowDays,
            calendar: .current,
            now: now
        )
    }

    /// 历史会话覆盖到的全部年份（倒序，始终包含当前年份）。
    func availableYears() -> [Int] {
        let currentYear = Calendar.current.component(.year, from: now)
        return Aggregation.availableYears(in: sessions, calendar: .current, fallbackYear: currentYear)
    }

    /// 指定年份的逐日年轮数据（含当日主 Focus）。
    func annualRingDays(for year: Int) -> [AnnualRingDay] {
        Aggregation.annualRings(year: year, sessions: sessions, calendar: .current, now: now)
    }

    /// 某项目的诚实活跃天数（只数有 ≥ 1 分钟投入的自然日数，绝不做断签羞辱）。
    func activeDays(for project: Project) -> Int {
        let projectSessions = sessions.filter { $0.projectId == project.id }
        return Aggregation.activeDays(sessions: projectSessions, calendar: .current, now: now)
    }

    /// 某项目的平均单次时长（分钟）。
    func averageSessionMinutes(for project: Project) -> Double {
        let completed = sessions.filter { $0.projectId == project.id && $0.endedAt != nil }
        guard !completed.isEmpty else { return 0 }
        let total = completed.reduce(0.0) { $0 + TimerEngine.totalSeconds(of: $1, at: now) }
        return (total / 60) / Double(completed.count)
    }

    // MARK: - Actions

    /// 新建项目。免费版超出活跃项目上限时返回 false 并设置付费墙语境。
    @discardableResult
    func createProject(
        title: String,
        goal: String? = nil,
        targetHours: Double? = nil,
        accentKey: String = "sage"
    ) async -> Bool {
        let allowed = isUnlocked || PlanLimits.free.canCreateProject(existingActive: activeProjects.count)
        guard allowed else {
            paywallContext = .createProject
            return false
        }
        let project = Project(
            title: title,
            goal: (goal?.isEmpty == true) ? nil : goal,
            targetHours: targetHours,
            accentKey: accentKey,
            sortOrder: nextSortOrder,
            updatedAt: Date()
        )
        do {
            try await projectRepository.save(project: project)
        } catch {
            setLastError(error, context: String(localized: "saving the project"))
        }
        projects.append(project)
        updateWidgetSnapshot()
        return true
    }

    func updateProject(_ project: Project) async {
        var updated = project
        updated.updatedAt = Date()
        do {
            try await projectRepository.save(project: updated)
        } catch {
            setLastError(error, context: String(localized: "saving the project"))
        }
        replace(updated)
        updateWidgetSnapshot()
    }

    func setArchived(_ project: Project, _ archived: Bool) async {
        var updated = project
        updated.isArchived = archived
        await updateProject(updated)
    }

    /// 长按拖拽排序（R1Q8）：按新顺序重写 sortOrder。
    func moveProject(activeAt from: Int, to: Int) async {
        var list = activeProjects
        guard list.indices.contains(from), list.indices.contains(to), from != to else { return }
        let moved = list.remove(at: from)
        list.insert(moved, at: to)
        for (idx, project) in list.enumerated() where project.sortOrder != idx {
            var updated = project
            updated.sortOrder = idx
            await updateProject(updated)
        }
    }

    /// 换项目/换 Deep Mode 前收掉其它未结束会话。
    ///
    /// 早先这里只 `pauseTimer()`：被暂停的那条会一直开着、没有入口再结算，
    /// 但 `totalHours` 仍把它算进去 —— 数字虚高且用户无法撤销。
    /// 现在按「结束」处理：时长如实保留，记录进账本，全局永远只有一条未结束会话。
    private func closeOtherOpenSessions(at now: Date) async {
        let open = sessions.filter { $0.endedAt == nil }
        guard !open.isEmpty else { return }
        for var session in open {
            TimerEngine.end(&session, at: now)
            session.updatedAt = now
            do {
                try await sessionRepository.save(session: session)
            } catch {
                setLastError(error, context: String(localized: "closing the previous session"))
                continue
            }
            replace(session)
            pushWatchSession(session)
        }
    }

    /// 一键开始：创建新会话并运行。若已有其它未结束会话，先按当前时刻结束它（全局同时最多一条）。
    /// focus 为可选的会话焦点（今天练什么），空串视为 nil。
    func startTimer(for project: Project, focus: String? = nil) async {
        await closeOtherOpenSessions(at: Date())
        let t = Date()
        let session = PracticeSession(
            projectId: project.id,
            startedAt: t,
            accumulatedSeconds: 0,
            lastResumedAt: t,
            focus: normalized(focus),
            updatedAt: t
        )
        do {
            try await sessionRepository.save(session: session)  // 状态变化立即落盘
        } catch {
            setLastError(error, context: String(localized: "starting the timer"))
        }
        sessions.append(session)
        now = t
        AmbientSoundEngine.shared.scheduleDeadline(nil)
        Haptics.play(.start)
        // 新的一次练习开始：上一条里程碑陈述已经过期
        justReachedMilestone = nil
        syncTicker()
        syncFlowDrift()
        updateWidgetSnapshot()
        pushWatchSession(session)
        notifier.cancel()
        liveActivity.start(
            projectTitle: project.title,
            focus: session.focus,
            deepMode: false,
            plannedMinutes: nil,
            startedAt: t
        )
    }

    /// Deep Mode 开始（R2Q6）：承诺时长、无暂停、离开 App 标记中断。
    func startDeepMode(project: Project, minutes: Int, focus: String?) async {
        guard minutes > 0 else { return }
        await closeOtherOpenSessions(at: Date())
        let t = Date()
        let session = PracticeSession(
            projectId: project.id,
            startedAt: t,
            accumulatedSeconds: 0,
            lastResumedAt: t,
            focus: normalized(focus),
            deepMode: true,
            plannedMinutes: minutes,
            updatedAt: t
        )
        do {
            try await sessionRepository.save(session: session)
        } catch {
            setLastError(error, context: String(localized: "starting Deep Mode"))
        }
        sessions.append(session)
        now = t
        justReachedMilestone = nil
        syncTicker()
        syncFlowDrift()
        updateWidgetSnapshot()
        pushWatchSession(session)
        liveActivity.start(
            projectTitle: project.title,
            focus: session.focus,
            deepMode: true,
            plannedMinutes: minutes,
            startedAt: t
        )
        // 到点提醒与到点收尾配套：数据不虚高（autoFinish），用户也知道该收手了。
        // 最后 30s 渐弱 + 到点停声 + 完成提示音交给引擎按 deadline 自己调度，
        // 锁屏/切后台后前台 ticker 被取消也不会丢。
        if let deadline = TimerEngine.deepModeDeadline(of: session) {
            AmbientSoundEngine.shared.scheduleDeadline(deadline)
            await notifier.schedule(projectTitle: project.title, minutes: minutes, at: deadline)
        } else {
            AmbientSoundEngine.shared.scheduleDeadline(nil)
        }
    }

    /// 暂停：运行段并入累计，会话保持打开（可恢复，未结束）。
    func pauseTimer() async {
        guard var running = runningSession else { return }
        let t = Date()
        TimerEngine.pause(&running, at: t)
        running.updatedAt = t
        do {
            try await sessionRepository.save(session: running)
        } catch {
            setLastError(error, context: String(localized: "pausing the timer"))
        }
        replace(running)
        now = t
        Haptics.play(.pause)
        syncTicker()
        updateWidgetSnapshot()
        pushWatchSession(running)
        // 暂停后到点提醒会误导（表已经不走了），先撤；恢复时重排
        notifier.cancel()
        // 暂停 = 会话停步，环境音跟着停（恢复后用户可再开）。
        AmbientSoundEngine.shared.scheduleDeadline(nil)
        AmbientSoundEngine.shared.stop()
        liveActivity.update(
            accumulatedSeconds: running.accumulatedSeconds,
            lastResumedAt: nil,
            interrupted: TimerEngine.isInterrupted(running)
        )
    }

    /// 恢复暂停中的会话（同项目的最近一个打开会话）。
    func resumeTimer(for project: Project) async {
        guard runningSession == nil else { return }
        guard var open = sessions.first(where: {
            $0.projectId == project.id && $0.endedAt == nil && $0.lastResumedAt == nil
        }) else {
            await startTimer(for: project)
            return
        }
        let t = Date()
        TimerEngine.start(&open, at: t)
        open.updatedAt = t
        do {
            try await sessionRepository.save(session: open)
        } catch {
            setLastError(error, context: String(localized: "resuming the timer"))
        }
        replace(open)
        now = t
        Haptics.play(.start)
        syncTicker()
        updateWidgetSnapshot()
        pushWatchSession(open)
        // App 重启后 Activity 已不在：resume 时无则重建
        if let project = projects.first(where: { $0.id == open.projectId }) {
            liveActivity.start(
                projectTitle: project.title,
                focus: open.focus,
                deepMode: open.deepMode,
                plannedMinutes: open.plannedMinutes,
                startedAt: open.startedAt,
                accumulatedSeconds: open.accumulatedSeconds,
                lastResumedAt: t,
                interrupted: TimerEngine.isInterrupted(open)
            )
            // Deep Mode 恢复：按承诺时刻重排到点提醒（已过期的会被守卫跳过）
            if open.deepMode, let deadline = TimerEngine.deepModeDeadline(of: open) {
                await notifier.schedule(
                    projectTitle: project.title,
                    minutes: open.plannedMinutes ?? 0,
                    at: deadline
                )
            }
        }
        if open.deepMode, let deadline = TimerEngine.deepModeDeadline(of: open) {
            AmbientSoundEngine.shared.scheduleDeadline(deadline)
        } else {
            AmbientSoundEngine.shared.scheduleDeadline(nil)
        }
    }

    /// 编辑未结束会话的焦点（计时页 focus 行，提交即落盘）。
    func updateFocus(_ text: String) async {
        guard var session = activeSession else { return }
        let trimmed = normalized(text)
        guard trimmed != session.focus else { return }
        session.focus = trimmed
        session.updatedAt = Date()
        do {
            try await sessionRepository.save(session: session)
        } catch {
            setLastError(error, context: String(localized: "saving your focus"))
        }
        replace(session)
        pushWatchSession(session)
    }

    /// 结束：暂停（若运行中）+ 标记结束时刻 + 反思备注（End sheet 的 Save）。
    /// 支持在暂停态直接结束，避免强迫用户先恢复再结束。
    func endTimer(note: String?) async {
        guard var session = activeSession else { return }
        let t = Date()
        if let note = normalized(note) {
            session.note = note
        }
        TimerEngine.end(&session, at: t)
        session.updatedAt = t
        do {
            try await sessionRepository.save(session: session)
        } catch {
            setLastError(error, context: String(localized: "finishing the session"))
        }
        replace(session)
        now = t
        syncTicker()
        syncFlowDrift()
        updateWidgetSnapshot()
        pushWatchSession(session)
        notifier.cancel()
        detectMilestone(for: session)
        if ReviewGate.recordSession(session, now: t) {
            reviewRequestTick += 1
        }
        Haptics.play(.complete)
        // 会话结束：环境音立即停，不把白噪音带出计时场景。
        AmbientSoundEngine.shared.scheduleDeadline(nil)
        AmbientSoundEngine.shared.stop()
        // 结束后锁屏留一张回顾卡（"45 min logged"），不是瞬间消失
        liveActivity.end(
            finalSeconds: session.accumulatedSeconds,
            interrupted: TimerEngine.isInterrupted(session),
            keepOnLockScreen: true
        )
    }

    /// Discard（R2Q2）：未结束会话整条丢弃、不进统计；调用方先做系统级二次确认。
    func discardRunningSession() async {
        guard let session = activeSession else { return }
        do {
            try await sessionRepository.delete(session: session)
        } catch {
            setLastError(error, context: String(localized: "discarding the session"))
        }
        sessions.removeAll { $0.id == session.id }
        pushWatchTombstone(for: session)
        AmbientSoundEngine.shared.scheduleDeadline(nil)
        AmbientSoundEngine.shared.stop()
        syncTicker()
        updateWidgetSnapshot()
        notifier.cancel()
        // 丢掉的东西不该在锁屏留痕
        liveActivity.end(finalSeconds: 0)
    }

    /// 手动补录（忘记点开始；R2Q3 入口在详情页）：起止时间 + 可选焦点 / 备注。
    ///
    /// 校验统一走 `SessionEditing`：拒绝倒挂、拒绝未来时间、拒绝超 24 小时。
    /// 补录的一律 `deepMode = false` —— 这条会话没真的在专注模式里跑过，
    /// 标成专注模式等于替用户编了一段他没经历的体验。
    @discardableResult
    func addManualSession(
        project: Project,
        start: Date,
        end: Date,
        note: String?,
        focus: String? = nil
    ) async -> SessionEditIssue? {
        if let issue = SessionEditing.validate(start: start, end: end, now: now) {
            return issue
        }
        let session = PracticeSession(
            projectId: project.id,
            startedAt: start,
            endedAt: end,
            accumulatedSeconds: end.timeIntervalSince(start),
            note: normalized(note),
            focus: normalized(focus),
            deepMode: false,
            updatedAt: end
        )
        do {
            try await sessionRepository.save(session: session)
        } catch {
            setLastError(error, context: String(localized: "adding a session"))
        }
        sessions.append(session)
        sessions.sort { $0.startedAt > $1.startedAt }
        updateWidgetSnapshot()
        pushWatchSession(session)
        return nil
    }

    /// 编辑已有会话（起止 / 累计 / 备注）。
    func updateSession(_ session: PracticeSession) async {
        var updated = session
        updated.updatedAt = Date()
        do {
            try await sessionRepository.save(session: updated)
        } catch {
            setLastError(error, context: String(localized: "saving the session"))
        }
        replace(updated)
        updateWidgetSnapshot()
        pushWatchSession(updated)
    }

    /// 编辑历史会话的起止时间与可选焦点/反思（保留 id / 创建时间 / 专注模式标记）。
    ///
    /// 与 `updateSession` 的区别：这条自己拼新值并校验，UI 只需要交字段值。
    @discardableResult
    func editSession(
        _ session: PracticeSession,
        start: Date,
        end: Date,
        focus: String? = nil,
        note: String? = nil,
        updateTextFields: Bool = false
    ) async -> SessionEditIssue? {
        if let issue = SessionEditing.validate(start: start, end: end, now: now) {
            return issue
        }
        var updated = session
        updated.startedAt = start
        updated.endedAt = end
        updated.accumulatedSeconds = end.timeIntervalSince(start)
        // 起止被改写后，原先的「首次离开」与「恢复时刻」不再对得上，
        // 留着会让中断判定凭空生效。清掉，让这条记录退回「一段确定的时间」。
        updated.leftAppAt = nil
        updated.lastResumedAt = nil
        if updateTextFields {
            updated.focus = normalized(focus)
            updated.note = normalized(note)
        }
        await updateSession(updated)
        return nil
    }

    /// 删除单条历史会话。误录 / 手滑双击开始，用户得能自己收场。
    func deleteSession(_ session: PracticeSession) async {
        do {
            try await sessionRepository.delete(session: session)
        } catch {
            setLastError(error, context: String(localized: "deleting a session"))
        }
        sessions.removeAll { $0.id == session.id }
        pushWatchTombstone(for: session)
        updateWidgetSnapshot()
    }

    /// 从第三方 CSV 导入（Toggl / iHour 一类）。
    ///
    /// 规则：
    /// - 项目按**标题不区分大小写**归并，本地没有的就建一个（导入属于迁移，不再受免费版项目数限制）。
    /// - 每条行落一条**已结束**会话：`startedAt` 来自文件，`endedAt = startedAt + 时长`。
    /// - 读不出的行只计数，不补默认值——迁移工具替用户编数据是最坏的失败方式。
    @discardableResult
    func importCSV(_ text: String) async throws -> CSVImportResult {
        let result = try CSVImporter.parse(text, now: now, calendar: .current)
        guard !result.isEmpty else { return result }

        var lookup: [String: Project] = [:]
        for project in projects {
            lookup[project.title.lowercased()] = project
        }
        var nextSortOrder = (projects.map(\.sortOrder).max() ?? -1) + 1
        // 导入的项目按顺序轮换强调色：全是同一个绿，列表里分不出谁是谁。
        // 直接写 rawValue，避免为了一个枚举让状态层依赖 DeeplogUI。
        let accentKeys = ["sage", "glacier", "clay", "lavender", "slate"]

        for row in result.rows {
            let key = row.projectTitle.lowercased()
            let project: Project
            if let existing = lookup[key] {
                project = existing
            } else {
                let created = Project(
                    title: row.projectTitle,
                    accentKey: accentKeys[nextSortOrder % accentKeys.count],
                    sortOrder: nextSortOrder,
                    updatedAt: Date()
                )
                nextSortOrder += 1
                do {
                    try await projectRepository.save(project: created)
                } catch {
                    setLastError(error, context: String(localized: "importing projects"))
                    continue
                }
                projects.append(created)
                lookup[key] = created
                project = created
            }

            let endedAt = row.startedAt.addingTimeInterval(row.durationSeconds)
            let imported = PracticeSession(
                projectId: project.id,
                startedAt: row.startedAt,
                endedAt: endedAt,
                accumulatedSeconds: row.durationSeconds,
                note: row.note,
                createdAt: endedAt,
                updatedAt: endedAt
            )
            do {
                try await sessionRepository.save(session: imported)
            } catch {
                setLastError(error, context: String(localized: "importing sessions"))
                continue
            }
            sessions.append(imported)
        }
        updateWidgetSnapshot()
        return result
    }

    /// CSV 导出（免费版仅买断开放；调用方先用付费墙语境判断）。
    func exportCSV() -> String {
        CSVExporter.export(sessions: sessions, projects: projects, at: now)
    }

    /// 全量备份（JSON）：项目与会话两个事实源，其余都是派生的，不进备份。
    /// 付费墙判断在调用方（与 CSV 导出一致）。
    func exportBackup() throws -> Data {
        try BackupCodec.encode(projects: projects, sessions: sessions, exportedAt: now)
    }

    /// 从备份恢复：**只补本地没有的 id，绝不覆盖已有记录**。
    ///
    /// 本地是用户此刻的事实，备份是过去某刻的副本。让副本覆盖事实等于用旧账改新账，
    /// 所以这里不做「冲突取新」。返回计划，界面如实汇报加了多少、跳过多少。
    @discardableResult
    func restoreBackup(from data: Data) async throws -> BackupMergePlan {
        let document = try BackupCodec.decode(data)
        let plan = BackupMerge.plan(
            document: document,
            localProjects: projects,
            localSessions: sessions
        )
        for project in plan.projectsToAdd {
            try await projectRepository.save(project: project)
        }
        for session in plan.sessionsToAdd {
            try await sessionRepository.save(session: session)
        }
        await load()
        return plan
    }

    /// CI 截图种子（-uiTestSeed 启动参数注入）：空库时生成演示项目与会话，
    /// 让 Home / 详情 / Insights 截图呈现真实内容。CI 模拟器的本地库是一次性的。
    func seedDemoDataIfNeeded() async {
        guard projects.isEmpty else { return }
        let piano = Project(
            title: "Piano",
            goal: "Play Chopin's Nocturnes",
            targetHours: 100,
            accentKey: "glacier",
            sortOrder: 0
        )
        let language = Project(
            title: "Language",
            goal: "Daily immersion",
            targetHours: 200,
            accentKey: "clay",
            sortOrder: 1
        )
        do {
            try await projectRepository.save(project: piano)
            try await projectRepository.save(project: language)
        } catch {
            setLastError(error, context: String(localized: "preparing sample data"))
        }
        projects.append(contentsOf: [piano, language])

        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        var generated: [PracticeSession] = []
        // 近 25 天：钢琴 18 次（20-95 分钟），语言 9 次。
        // 钢琴放晚上（最近有动态）：Home 主图落在钢琴上，进度环 52% 比 2.6% 小凸点上相
        let pianoPattern: [TimeInterval] = [95, 62, 0, 48, 80, 0, 35, 90, 55, 0, 72, 41, 63, 0, 88, 30, 58, 76, 0, 44, 66, 0, 52, 81, 47]
        for (offset, minutes) in pianoPattern.enumerated() where minutes > 0 {
            let day = cal.date(byAdding: .day, value: -offset, to: today)!
            let start = cal.date(bySettingHour: 20, minute: 0, second: 0, of: day)!
            let end = start.addingTimeInterval(minutes * 60)
            generated.append(PracticeSession(
                projectId: piano.id,
                startedAt: start,
                endedAt: end,
                accumulatedSeconds: minutes * 60,
                note: offset % 3 == 0 ? "Chopin Nocturne practice" : nil
            ))
        }
        let langPattern: [TimeInterval] = [40, 0, 65, 30, 0, 55, 0, 48, 72]
        for (offset, minutes) in langPattern.enumerated() where minutes > 0 {
            let day = cal.date(byAdding: .day, value: -offset, to: today)!
            let start = cal.date(bySettingHour: 9, minute: 30, second: 0, of: day)!
            let end = start.addingTimeInterval(minutes * 60)
            generated.append(PracticeSession(
                projectId: language.id,
                startedAt: start,
                endedAt: end,
                accumulatedSeconds: minutes * 60,
                focus: "Listening drill"
            ))
        }
        for session in generated {
            try? await sessionRepository.save(session: session)
        }
        sessions.append(contentsOf: generated)
        sessions.sort { $0.startedAt > $1.startedAt }
        updateWidgetSnapshot()
    }

    /// 只在 `-uiTestCompletion` 下用：把项目累计推到门槛下方，再造一个「承诺 25 分钟、
    /// 实际时间已过」的 Deep Mode，然后走**真实的**到点收尾路径。
    ///
    /// 为什么不直接构造一个完成态视图：那样只能证明视图能画出来，证明不了
    /// 「到点收尾 → 判定里程碑 → 完成态拿到数据」这条链是通的。这里除了把时钟
    /// 挪到过去，其余每一步都走产品代码。
    func prepareCompletionDemoForUITest() async {
        guard let piano = projects.first(where: { $0.title == "Piano" }) else { return }

        // 同一模拟器上跑过前面的走查时可能留着一条运行中的会话。
        // runningSession 只认第一条，留着它就会让下面的收尾落到错误的对象上。
        if var stray = runningSession {
            TimerEngine.end(&stray, at: Date())
            try? await sessionRepository.save(session: stray)
            if let index = sessions.firstIndex(where: { $0.id == stray.id }) {
                sessions[index] = stray
            }
        }

        // 现有约 19.7 h，补到 24.9 h，好让 25 分钟这次正好跨过 25 小时门槛。
        // 补的那段放在 40 天前：落在免费版 30 天热力图窗口之外，不干扰同日期的走查判断。
        let gap = 24.9 - totalHours(of: piano)
        if gap > 0,
           let back = Calendar.current.date(byAdding: .day, value: -40, to: Date()) {
            let filler = PracticeSession(
                projectId: piano.id,
                startedAt: back,
                endedAt: back.addingTimeInterval(gap * 3600),
                accumulatedSeconds: gap * 3600,
                note: "older session imported"
            )
            try? await sessionRepository.save(session: filler)
            sessions.append(filler)
        }

        // 承诺 25 分钟、25 分钟前开始：deadline 恰好到达，收尾该在这一刻发生。
        let start = Date().addingTimeInterval(-25 * 60)
        let running = PracticeSession(
            projectId: piano.id,
            startedAt: start,
            accumulatedSeconds: 0,
            lastResumedAt: start,
            focus: "Chopin Nocturne, bars 1–16",
            deepMode: true,
            plannedMinutes: 25
        )
        try? await sessionRepository.save(session: running)
        sessions.append(running)
        sessions.sort { $0.startedAt > $1.startedAt }

        now = Date()
        await handleForeground()
    }

    // MARK: - Deep Mode 收尾与中断

    /// 首次进 Deep Mode 前请求通知权限（不在 App 启动就弹）。
    func prepareDeepModeNotifications() async {
        await notifier.requestAuthorizationIfNeeded()
    }

    /// 用户看过完成态后清空（计时页 Done）。
    func dismissCompletedDeepMode() {
        justCompletedDeepMode = nil
        justReachedMilestone = nil
    }

    /// Deep Mode 到点收尾：越过承诺时刻即按承诺时刻结束并落盘。
    /// 裁掉超时部分——用户练完把手机放下，不该在统计里变成「练了一整天」。
    private func autoFinishDeepModeIfNeeded() {
        guard let running = runningSession,
              let deadline = TimerEngine.autoFinishDate(of: running, at: now) else { return }
        var finished = running
        TimerEngine.end(&finished, at: deadline)
        finished.updatedAt = deadline
        replace(finished)
        pushWatchSession(finished)
        justCompletedDeepMode = finished
        detectMilestone(for: finished)
        if ReviewGate.recordSession(finished, now: deadline) {
            reviewRequestTick += 1
        }
        ticker?.cancel()
        ticker = nil
        updateWidgetSnapshot()
        notifier.cancel()
        liveActivity.end(
            finalSeconds: finished.accumulatedSeconds,
            interrupted: TimerEngine.isInterrupted(finished),
            keepOnLockScreen: true
        )
        persistInBackground(finished, context: String(localized: "saving Deep Mode"))
        // 引擎后台到点调度可能与前台 ticker 同时收尾：complete 是幂等的，
        // 谁先到谁触发「停声 + 完成提示音」，避免响两次。
        AmbientSoundEngine.shared.completeDeepModeDeadline()
        AmbientSoundEngine.shared.scheduleDeadline(nil)
    }

    /// 离开 App 时给运行中的 Deep Mode 盖中断戳（只记第一次）。
    /// 计时继续走（无暂停是 Deep Mode 的卖点），中断是质量标记而非惩罚。
    private func markLeftAppIfNeeded() {
        guard var running = runningSession, running.deepMode, running.leftAppAt == nil else { return }
        running.leftAppAt = Date()
        running.updatedAt = Date()
        replace(running)
        pushWatchSession(running)
        liveActivity.update(
            accumulatedSeconds: running.accumulatedSeconds,
            lastResumedAt: running.lastResumedAt,
            interrupted: true
        )
        persistInBackground(running, context: String(localized: "marking the session interrupted"))
    }

    /// 后台路径用：内存状态已更新，持久化异步补齐（系统给的收尾时间很短）。
    private func persistInBackground(_ session: PracticeSession, context: String) {
        let repository = sessionRepository
        Task {
            do {
                try await repository.save(session: session)
            } catch {
                self.setLastError(error, context: context)
            }
        }
    }

    // MARK: - Private

    /// 判定这次收尾是否跨过里程碑。
    ///
    /// 做法是用「结束后的项目累计」减去「本次会话时长」反推结束前累计，
    /// 而不是单独维护一个历史累计数——历史累计一旦独立存储，就会和会话表对不上，
    /// 而「记录说真话」是这款产品的前提。会话被编辑改小、被删除，这里自然跟着变。
    private func detectMilestone(for session: PracticeSession) {
        let endedAt = session.endedAt ?? now
        let hoursAfter = sessions
            .filter { $0.projectId == session.projectId }
            .reduce(0.0) { $0 + TimerEngine.totalSeconds(of: $1, at: endedAt) } / 3600
        let sessionHours = TimerEngine.totalSeconds(of: session, at: endedAt) / 3600
        let hoursBefore = max(0, hoursAfter - sessionHours)

        guard let hours = Milestone.crossed(
            previousHours: hoursBefore,
            currentHours: hoursAfter
        ) else { return }

        justReachedMilestone = MilestoneHit(
            hours: hours,
            projectTitle: projects.first { $0.id == session.projectId }?.title ?? ""
        )
        Haptics.play(.milestone)
    }

    /// ticker 生命周期跟随运行会话：运行中每秒刷新显示，暂停/结束后停止。
    /// 每秒顺带检查 Deep Mode 是否已越过承诺时刻——到点即收尾，不靠用户操作。
    /// 最后 30s 渐弱与到点停声已下沉到 `AmbientSoundEngine` 的 deadline 任务，
    /// 切后台/锁屏时 ticker 被取消也不会丢掉收尾。
    private func syncTicker() {
        if runningSession != nil && ticker == nil {
            ticker = Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(1))
                    guard let self else { return }
                    self.now = Date()
                    self.autoFinishDeepModeIfNeeded()
                    self.syncFlowDrift()
                }
            }
        } else if runningSession == nil, let ticker {
            ticker.cancel()
            self.ticker = nil
        }
    }

    /// Flow Drift 只看当前会话的专注秒数；暂停/结束后归零，新会话重新暖机。
    private func syncFlowDrift() {
        let focusSeconds: TimeInterval
        if let running = runningSession {
            focusSeconds = TimerEngine.totalSeconds(of: running, at: now)
        } else {
            focusSeconds = 0
        }
        AmbientSoundEngine.shared.updateFlowDrift(focusElapsedSeconds: focusSeconds)
    }

    /// 把当前 Deep Mode 的承诺时刻同步给声音引擎（回前台/切后台时校准）。
    private func syncSoundDeadline() {
        if let running = runningSession,
           running.deepMode,
           let deadline = TimerEngine.deepModeDeadline(of: running) {
            AmbientSoundEngine.shared.scheduleDeadline(deadline)
        } else {
            AmbientSoundEngine.shared.scheduleDeadline(nil)
        }
    }

    private func replace(_ project: Project) {
        if let idx = projects.firstIndex(where: { $0.id == project.id }) {
            projects[idx] = project
        }
    }

    private func replace(_ session: PracticeSession) {
        if let idx = sessions.firstIndex(where: { $0.id == session.id }) {
            sessions[idx] = session
        } else {
            sessions.append(session)
            sessions.sort { $0.startedAt > $1.startedAt }
        }
    }

    private func setLastError(_ error: Error, context: String) {
        lastError = String(localized: "Something went wrong while \(context): \(error.localizedDescription)")
    }

    /// 视图展示错误后调用（私有 setter 的对外清理入口）。
    func clearError() {
        lastError = nil
    }

    /// 视图主动报告错误（私有 setter 的对外写入入口）。
    func reportError(_ message: String) {
        lastError = message
    }

    /// 去掉首尾空白；全是空白视为没填（返回 nil）。
    ///
    /// 早先这里只判空却把**原串**返回，于是 "  Chopin  " 原样进库，
    /// 再进海报、CSV 与分享文案。回归用例 `testFocusCanBeEditedWhilePaused` 抓到的就是这个。
    private func normalized(_ text: String?) -> String? {
        guard let text else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private var nextSortOrder: Int {
        (projects.map(\.sortOrder).max() ?? -1) + 1
    }

    /// Widget 快照（Task 10 / 2.0 统一写入器）：与所有 AppIntents 共用唯一共享函数，
    /// 彻底杜绝 App 与桌面组件之间的状态断层。
    private func updateWidgetSnapshot() {
        WidgetSnapshotBuilder.persist(
            projects: projects,
            sessions: sessions,
            preferredProjectId: currentProject?.id,
            calendar: .current,
            now: now
        )
        pushWatchSnapshot()
    }

    // MARK: - Apple Watch sync (WATCH-SPEC §4)

    /// 整份 Watch 快照（覆盖式 applicationContext）：项目、当前活跃会话、近 30 天最多 60 条会话。
    func refreshWatchSnapshot() {
        pushWatchSnapshot()
    }

    private func pushWatchSnapshot() {
        let snapshotTime = Date()
        let cal = Calendar.current
        let cutoff = cal.date(byAdding: .day, value: -30, to: snapshotTime) ?? snapshotTime
        let recent = sessions
            .filter { ($0.endedAt ?? $0.startedAt) >= cutoff }
            .sorted { $0.startedAt > $1.startedAt }
            .prefix(60)
            .map(watchSessionDTO)

        let year = cal.component(.year, from: snapshotTime)
        let yearStart = cal.date(from: DateComponents(year: year, month: 1, day: 1)) ?? snapshotTime
        let yearSessions = sessions.filter { ($0.endedAt ?? $0.startedAt) >= yearStart }
        let activeDays = Aggregation.activeDays(sessions: yearSessions, calendar: cal, now: snapshotTime)
        let totalSeconds = yearSessions.reduce(0.0) { $0 + TimerEngine.totalSeconds(of: $1, at: snapshotTime) }
        let themeId = UserDefaults(suiteName: Persistence.appGroupID)?
            .string(forKey: "widgetThemeSelected") ?? "midnight"

        let snapshot = WatchSyncSnapshot(
            generatedAt: snapshotTime,
            selectedProjectId: currentProject?.id,
            themeId: themeId,
            isProUnlocked: isUnlocked,
            projects: projects.map { watchProjectDTO($0, at: snapshotTime) },
            activeSession: activeSession.map(watchSessionDTO),
            recentSessions: Array(recent),
            yearlyActiveDays: activeDays,
            yearlyTotalSeconds: totalSeconds,
            yearlyDailyMinutes: yearlyDailyMinutes(at: snapshotTime, calendar: cal)
        )
        WatchSyncBridge.shared.pushSnapshot(snapshot)
    }

    private func yearlyDailyMinutes(at snapshotTime: Date, calendar cal: Calendar) -> [Int] {
        let year = cal.component(.year, from: snapshotTime)
        let yearStart = cal.date(from: DateComponents(year: year, month: 1, day: 1)) ?? snapshotTime
        let dayCount = cal.range(of: .day, in: .year, for: yearStart)?.count ?? 365
        var minutes = [Int](repeating: 0, count: dayCount)
        for session in sessions {
            guard let endedAt = session.endedAt, endedAt >= yearStart else { continue }
            let day = cal.startOfDay(for: endedAt)
            let offset = cal.dateComponents([.day], from: yearStart, to: day).day ?? -1
            guard offset >= 0, offset < dayCount else { continue }
            let seconds = TimerEngine.totalSeconds(of: session, at: snapshotTime)
            minutes[offset] += Int((seconds / 60).rounded())
        }
        return minutes
    }

    private func pushWatchSession(_ session: PracticeSession) {
        WatchSyncBridge.shared.pushSession(watchSessionDTO(session))
    }

    private func pushWatchTombstone(for session: PracticeSession) {
        let dto = WatchSyncSessionDTO(
            id: session.id,
            projectId: session.projectId,
            startedAt: session.startedAt,
            endedAt: nil,
            pausedAt: nil,
            pausedDuration: 0,
            isDeepMode: session.deepMode,
            targetDuration: nil,
            focusNote: nil,
            updatedAt: Date(),
            isDeleted: true
        )
        WatchSyncBridge.shared.pushSession(dto)
    }

    /// 手机收到手表发来的单条会话：按纯函数合并引擎决胜，落盘后回推整份快照。
    func applyWatchSession(_ dto: WatchSyncSessionDTO) async {
        let openOrSame = sessions
            .filter { $0.id == dto.id || $0.endedAt == nil }
            .map(watchSessionDTO)
        let result = SessionSyncMerge.merge(local: openOrSame, incoming: [dto])
        var changed = false
        var endedFromWatch: PracticeSession?
        var deletedFromWatch = false
        for merged in result.merged {
            let local = sessions.first { $0.id == merged.id }
            if merged.isDeleted {
                if let local {
                    do {
                        try await sessionRepository.delete(session: local)
                        sessions.removeAll { $0.id == local.id }
                        changed = true
                        deletedFromWatch = true
                        endedFromWatch = nil
                    } catch {
                        setLastError(error, context: String(localized: "discarding the session"))
                    }
                }
                continue
            }
            if let local, watchSessionDTO(local) == merged { continue }
            let session = practiceSession(from: merged)
            do {
                try await sessionRepository.save(session: session)
                replace(session)
                changed = true
                if session.endedAt != nil {
                    endedFromWatch = session
                    deletedFromWatch = false
                }
            } catch {
                setLastError(error, context: String(localized: "saving the session"))
            }
        }
        guard changed else { return }
        now = Date()
        autoFinishDeepModeIfNeeded()
        syncTicker()
        reconcileSessionAfterWatchChange(ended: endedFromWatch, deleted: deletedFromWatch)
        updateWidgetSnapshot()
    }

    /// 手表端开始/暂停/恢复/结束/删除后，iPhone 侧把计时状态外溢同步到锁屏、到点提醒与音景。
    private func reconcileSessionAfterWatchChange(ended: PracticeSession?, deleted: Bool) {
        if let active = activeSession {
            guard let project = projects.first(where: { $0.id == active.projectId }) else { return }
            if let resumedAt = active.lastResumedAt {
                liveActivity.start(
                    projectTitle: project.title,
                    focus: active.focus,
                    deepMode: active.deepMode,
                    plannedMinutes: active.plannedMinutes,
                    startedAt: active.startedAt,
                    accumulatedSeconds: active.accumulatedSeconds,
                    lastResumedAt: resumedAt,
                    interrupted: TimerEngine.isInterrupted(active)
                )
                if active.deepMode, let deadline = TimerEngine.deepModeDeadline(of: active), deadline > Date() {
                    let minutes = active.plannedMinutes ?? 0
                    Task { await notifier.schedule(projectTitle: project.title, minutes: minutes, at: deadline) }
                } else {
                    notifier.cancel()
                }
            } else {
                notifier.cancel()
                liveActivity.update(
                    accumulatedSeconds: active.accumulatedSeconds,
                    lastResumedAt: nil,
                    interrupted: TimerEngine.isInterrupted(active)
                )
            }
            syncSoundDeadline()
        } else {
            notifier.cancel()
            syncSoundDeadline()
            if deleted {
                liveActivity.end(finalSeconds: 0)
            } else if let ended {
                liveActivity.end(
                    finalSeconds: ended.accumulatedSeconds,
                    interrupted: TimerEngine.isInterrupted(ended),
                    keepOnLockScreen: true
                )
            }
        }
    }

    private func watchProjectDTO(_ project: Project, at snapshotTime: Date) -> WatchSyncProjectDTO {
        let totalSeconds = sessions
            .filter { $0.projectId == project.id }
            .reduce(0.0) { $0 + TimerEngine.totalSeconds(of: $1, at: snapshotTime) }
        return WatchSyncProjectDTO(
            id: project.id,
            name: project.title,
            accentId: project.accentKey,
            isArchived: project.isArchived,
            sortOrder: project.sortOrder,
            updatedAt: project.updatedAt ?? project.createdAt,
            totalSeconds: totalSeconds
        )
    }

    private func watchSessionDTO(_ session: PracticeSession) -> WatchSyncSessionDTO {
        let pausedDuration: TimeInterval
        let pausedAt: Date?
        if let endedAt = session.endedAt {
            pausedDuration = max(0, endedAt.timeIntervalSince(session.startedAt) - session.accumulatedSeconds)
            pausedAt = nil
        } else if let resumedAt = session.lastResumedAt {
            pausedDuration = max(0, resumedAt.timeIntervalSince(session.startedAt) - session.accumulatedSeconds)
            pausedAt = nil
        } else {
            // 本地暂停态没有暂停时刻字段：用 startedAt + 已累计秒数还原静止的暂停点。
            pausedDuration = 0
            pausedAt = session.startedAt.addingTimeInterval(session.accumulatedSeconds)
        }
        return WatchSyncSessionDTO(
            id: session.id,
            projectId: session.projectId,
            startedAt: session.startedAt,
            endedAt: session.endedAt,
            pausedAt: pausedAt,
            pausedDuration: pausedDuration,
            isDeepMode: session.deepMode,
            targetDuration: session.plannedMinutes.map { Double($0) * 60 },
            focusNote: session.note ?? session.focus,
            updatedAt: session.updatedAt ?? session.endedAt ?? session.lastResumedAt ?? session.startedAt,
            isDeleted: false
        )
    }

    private func practiceSession(from dto: WatchSyncSessionDTO) -> PracticeSession {
        let planned = dto.targetDuration.map { Int(($0 / 60).rounded()) }
        if let endedAt = dto.endedAt {
            return PracticeSession(
                id: dto.id,
                projectId: dto.projectId,
                startedAt: dto.startedAt,
                endedAt: endedAt,
                accumulatedSeconds: max(0, endedAt.timeIntervalSince(dto.startedAt) - dto.pausedDuration),
                note: dto.focusNote,
                focus: dto.focusNote,
                deepMode: dto.isDeepMode,
                plannedMinutes: planned,
                createdAt: dto.startedAt,
                updatedAt: dto.updatedAt
            )
        }
        if let pausedAt = dto.pausedAt {
            return PracticeSession(
                id: dto.id,
                projectId: dto.projectId,
                startedAt: dto.startedAt,
                endedAt: nil,
                accumulatedSeconds: max(0, pausedAt.timeIntervalSince(dto.startedAt) - dto.pausedDuration),
                lastResumedAt: nil,
                note: dto.focusNote,
                focus: dto.focusNote,
                deepMode: dto.isDeepMode,
                plannedMinutes: planned,
                createdAt: dto.startedAt,
                updatedAt: dto.updatedAt
            )
        }
        return PracticeSession(
            id: dto.id,
            projectId: dto.projectId,
            startedAt: dto.startedAt,
            endedAt: nil,
            accumulatedSeconds: 0,
            lastResumedAt: dto.startedAt.addingTimeInterval(dto.pausedDuration),
            note: dto.focusNote,
            focus: dto.focusNote,
            deepMode: dto.isDeepMode,
            plannedMinutes: planned,
            createdAt: dto.startedAt,
            updatedAt: dto.updatedAt
        )
    }
}

/// 一次里程碑达成。只承载「一句话陈述」所需的两样东西：
/// 到达的小时数，以及是哪个项目——文案本身交给 `Milestone.line(for:)`。
struct MilestoneHit: Identifiable {
    let id = UUID()
    let hours: Double
    let projectTitle: String

    var line: String { Milestone.line(for: hours) }
}
