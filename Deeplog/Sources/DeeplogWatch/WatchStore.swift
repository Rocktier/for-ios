import Foundation
import Observation
import UserNotifications
import DeeplogCore
import DeeplogUI

/// Watch 端唯一状态容器（WATCH-SPEC §3 / §4.1）。
///
/// 本机持久化在 App Group UserDefaults：手表离开手机仍可独立开表、暂停、收表；
/// 每次本地会话变化通过 `WatchSyncBridge` 的 userInfo/实时通道推给 iPhone，
/// 手机端用 `SessionSyncMerge` 做确定性合并并回推整份快照。
@MainActor
@Observable
final class WatchStore {
    private static let defaultsKey = "deeplog.watch.localState.v1"
    private static let notificationID = "deeplog.watch.deepmode.deadline"
    private static let appGroup = "group.com.rocktier.deeplog"

    private(set) var projects: [WatchSyncProjectDTO] = []
    private(set) var sessions: [WatchSyncSessionDTO] = []
    private(set) var selectedProjectId: UUID?
    private(set) var themeId: String = "midnight"
    private(set) var isProUnlocked: Bool = false
    private(set) var snapshotGeneratedAt: Date?
    private(set) var yearlyActiveDays: Int = 0
    private(set) var yearlyTotalSeconds: TimeInterval = 0
    private(set) var yearlyDailyMinutes: [Int] = []
    /// 最近一次进入计时页前用户设定的 Deep Mode 分钟数（15–180，5 分钟步进）。
    var lastDeepMinutes: Int = 25
    /// 是否处于结束速记页。
    var isShowingEndNote = false
    /// 刚刚结束、等待速记确认的那条会话（已落本地，Save 只补备注）。
    private(set) var justEnded: WatchSyncSessionDTO?
    /// 结束速记页的默认草稿。
    var endNoteDraft = ""

    private struct Cache: Codable {
        var projects: [WatchSyncProjectDTO]
        var sessions: [WatchSyncSessionDTO]
        var selectedProjectId: UUID?
        var themeId: String
        var isProUnlocked: Bool
        var snapshotGeneratedAt: Date?
        var yearlyActiveDays: Int
        var yearlyTotalSeconds: TimeInterval
        var yearlyDailyMinutes: [Int]?
        var lastDeepMinutes: Int
    }

    init() {
        loadCache()
        seedForUITestsIfNeeded()
        registerBridge()
    }

    // MARK: - Bridge

    func activateBridge() {
        WatchSyncBridge.shared.activate()
    }

    private func registerBridge() {
        WatchSyncBridge.shared.setSnapshotHandler { [weak self] snapshot in
            Task { @MainActor [weak self] in
                self?.apply(snapshot)
            }
        }
        WatchSyncBridge.shared.setSessionHandler { [weak self] dto in
            Task { @MainActor [weak self] in
                self?.applyIncoming(dto)
            }
        }
    }

    // MARK: - Derived state

    var activeSession: WatchSyncSessionDTO? {
        sessions
            .filter { $0.isOpenAndAlive }
            .max { lhs, rhs in
                if lhs.startedAt != rhs.startedAt { return lhs.startedAt < rhs.startedAt }
                return lhs.updatedAt < rhs.updatedAt
            }
    }

    var activeProjects: [WatchSyncProjectDTO] {
        projects
            .filter { !$0.isArchived }
            .sorted { ($0.sortOrder, $0.id.uuidString) < ($1.sortOrder, $1.id.uuidString) }
    }

    var selectedProject: WatchSyncProjectDTO? {
        if let id = selectedProjectId,
           let match = activeProjects.first(where: { $0.id == id }) {
            return match
        }
        if let active = activeSession,
           let match = activeProjects.first(where: { $0.id == active.projectId }) {
            return match
        }
        return activeProjects.first
    }

    var selectedProjectIndex: Int {
        guard let project = selectedProject,
              let idx = activeProjects.firstIndex(where: { $0.id == project.id }) else { return 0 }
        return idx
    }

    var pendingCount: Int {
        let watermark = snapshotGeneratedAt ?? .distantPast
        return sessions.filter { !$0.isDeleted && $0.updatedAt > watermark }.count
    }

    var liveSessions: [PracticeSession] {
        sessions.filter { !$0.isDeleted }.map(Self.practiceSession(from:))
    }

    func todaySeconds(at now: Date = Date()) -> TimeInterval {
        let cal = Calendar.current
        let start = cal.startOfDay(for: now)
        let end = cal.date(byAdding: .day, value: 1, to: start) ?? now
        return windowSeconds(from: start, to: end, at: now)
    }

    func weekSeconds(at now: Date = Date()) -> TimeInterval {
        let cal = Calendar.current
        let start = cal.dateInterval(of: .weekOfYear, for: now)?.start ?? cal.startOfDay(for: now)
        let end = cal.date(byAdding: .weekOfYear, value: 1, to: start) ?? now
        return windowSeconds(from: start, to: end, at: now)
    }

    /// 窗口内总秒数：已结束会话走 Aggregation，进行中/暂停中的活会话补上窗口内那段。
    private func windowSeconds(from start: Date, to end: Date, at now: Date) -> TimeInterval {
        var total = Aggregation.hours(from: start, to: end, of: nil, in: liveSessions, at: now) * 3600
        if let active = activeSession {
            total += liveOverlap(of: active, from: start, to: end, at: now)
        }
        return total
    }

    private func liveOverlap(of dto: WatchSyncSessionDTO, from start: Date, to end: Date, at now: Date) -> TimeInterval {
        let s = max(dto.startedAt, start)
        let e = min(dto.endedAt ?? dto.pausedAt ?? now, min(end, now))
        guard e > s else { return 0 }
        return max(0, e.timeIntervalSince(s) - dto.pausedDuration)
    }

    func projectTotalSeconds(projectId: UUID, at now: Date = Date()) -> TimeInterval {
        let base = projects.first(where: { $0.id == projectId })?.totalSeconds ?? 0
        let watermark = snapshotGeneratedAt ?? .distantPast
        // DTO.totalSeconds 是手机端生成快照时的历史累计（不受 30 天窗口截断）；
        // 本地只补快照之后新增/继续增长的增量，避免重复计数。
        let delta = sessions
            .filter { !$0.isDeleted && $0.projectId == projectId }
            .reduce(0.0) { sum, dto in
                let current = elapsedUpTo(dto, now)
                let atSnapshot = elapsedUpTo(dto, watermark)
                return sum + max(0, current - atSnapshot)
            }
        return max(0, base + delta)
    }

    private func elapsedUpTo(_ dto: WatchSyncSessionDTO, _ time: Date) -> TimeInterval {
        guard dto.startedAt < time else { return 0 }
        let end = min(dto.endedAt ?? dto.pausedAt ?? time, time)
        return max(0, end.timeIntervalSince(dto.startedAt) - dto.pausedDuration)
    }

    /// 近 7 天（旧 → 新）每日秒数，给腕上台账柱状条。
    func lastSevenDaysSeconds(at now: Date = Date()) -> [TimeInterval] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: now)
        let sessions = liveSessions
        return (0..<7).reversed().map { offset in
            guard let day = cal.date(byAdding: .day, value: -offset, to: today),
                  let next = cal.date(byAdding: .day, value: 1, to: day) else { return 0 }
            var total = Aggregation.hours(from: day, to: next, of: nil, in: sessions, at: now) * 3600
            if let active = activeSession {
                total += liveOverlap(of: active, from: day, to: next, at: now)
            }
            return total
        }
    }

    func ringDays(at now: Date = Date()) -> [AnnualRingDay] {
        let calendar = Calendar.current
        let year = calendar.component(.year, from: now)
        let localDays = Aggregation.annualRings(year: year, sessions: liveSessions, calendar: calendar, now: now)
        let cutoff = calendar.date(byAdding: .day, value: -30, to: now) ?? now

        var days = localDays
        // Pro 的完整年轮：超过 30 天的历史来自快照的紧凑每日分钟数组；
        // 最近 30 天仍用本地实时会话覆盖，确保刚完成的练习立即出现在环上。
        if isProUnlocked, !yearlyDailyMinutes.isEmpty,
           let yearStart = calendar.date(from: DateComponents(year: year, month: 1, day: 1)) {
            days = localDays.enumerated().map { idx, localDay in
                if localDay.date >= cutoff { return localDay }
                guard idx < yearlyDailyMinutes.count else { return localDay }
                let minutes = yearlyDailyMinutes[idx]
                guard minutes > 0 else { return localDay }
                let date = calendar.date(byAdding: .day, value: idx, to: yearStart) ?? localDay.date
                return AnnualRingDay(
                    date: date,
                    dayOfYear: localDay.dayOfYear,
                    hours: Double(minutes) / 60.0
                )
            }
        }
        guard !isProUnlocked else { return days }
        return days.map { day in
            day.date >= cutoff
                ? day
                : AnnualRingDay(date: day.date, dayOfYear: day.dayOfYear, hours: 0)
        }
    }

    func elapsed(of dto: WatchSyncSessionDTO, at now: Date) -> TimeInterval {
        let end = dto.endedAt ?? dto.pausedAt ?? now
        return max(0, end.timeIntervalSince(dto.startedAt) - dto.pausedDuration)
    }

    // MARK: - Actions

    func select(projectId: UUID) {
        selectedProjectId = projectId
        persist()
    }

    func crownSelect(offset: Int) {
        let list = activeProjects
        guard !list.isEmpty else { return }
        let current = selectedProjectIndex
        let next = min(list.count - 1, max(0, current + offset))
        if list[next].id != selectedProjectId {
            selectedProjectId = list[next].id
            persist()
        }
    }

    func startOpen() {
        guard let project = selectedProject else { return }
        let now = Date()
        closeOpenSessions(at: now, except: nil)
        let session = WatchSyncSessionDTO(
            id: UUID(),
            projectId: project.id,
            startedAt: now,
            updatedAt: now
        )
        sessions.insert(session, at: 0)
        trimSessions()
        persist()
        WatchSyncBridge.shared.pushSession(session)
    }

    func startDeep(minutes: Int) {
        guard let project = selectedProject else { return }
        let clamped = min(180, max(15, (minutes / 5) * 5))
        lastDeepMinutes = clamped
        let now = Date()
        closeOpenSessions(at: now, except: nil)
        let session = WatchSyncSessionDTO(
            id: UUID(),
            projectId: project.id,
            startedAt: now,
            isDeepMode: true,
            targetDuration: TimeInterval(clamped * 60),
            updatedAt: now
        )
        sessions.insert(session, at: 0)
        trimSessions()
        persist()
        WatchSyncBridge.shared.pushSession(session)
        scheduleDeadline(projectName: project.name, minutes: clamped, at: now.addingTimeInterval(TimeInterval(clamped * 60)))
    }

    func pause() {
        guard let active = activeSession, active.pausedAt == nil else { return }
        let now = Date()
        let updated = replacing(active, pausedAt: now, pausedDuration: active.pausedDuration, endedAt: active.endedAt, note: active.focusNote, updatedAt: now)
        replace(updated)
        cancelDeadline()
        WatchSyncBridge.shared.pushSession(updated)
    }

    func resume() {
        guard let active = activeSession, let pausedAt = active.pausedAt else { return }
        let now = Date()
        let paused = active.pausedDuration + max(0, now.timeIntervalSince(pausedAt))
        let updated = replacing(active, pausedAt: nil, pausedDuration: paused, endedAt: active.endedAt, note: active.focusNote, updatedAt: now)
        replace(updated)
        if active.isDeepMode, let target = active.targetDuration {
            let deadline = active.startedAt.addingTimeInterval(target + paused)
            if deadline > now, let project = projects.first(where: { $0.id == active.projectId }) {
                scheduleDeadline(projectName: project.name, minutes: Int(target / 60), at: deadline)
            }
        }
        WatchSyncBridge.shared.pushSession(updated)
    }

    /// 结束当前计时并进入速记页。会话立即落盘，速记 Save 只补备注。
    func endActive() {
        guard let active = activeSession else { return }
        finish(active, at: Date())
    }

    /// Deep Mode 到点：按承诺时刻收尾，不把超时算进工时。
    func finishDeepAtDeadline() {
        guard let active = activeSession,
              active.isDeepMode,
              let target = active.targetDuration else { return }
        let deadline = active.startedAt.addingTimeInterval(target + active.pausedDuration)
        finish(active, at: deadline)
    }

    private func finish(_ active: WatchSyncSessionDTO, at end: Date) {
        let now = Date()
        let extraPause = active.pausedAt.map { max(0, end.timeIntervalSince($0)) } ?? 0
        let updated = replacing(
            active,
            pausedAt: nil,
            pausedDuration: active.pausedDuration + extraPause,
            endedAt: end,
            note: active.focusNote,
            updatedAt: now
        )
        replace(updated)
        cancelDeadline()
        justEnded = updated
        endNoteDraft = ""
        isShowingEndNote = true
        WatchSyncBridge.shared.pushSession(updated)
    }

    /// 速记页主按钮：补上（或跳过）备注并退出速记页。
    func saveEndNote() {
        guard let ended = justEnded else {
            isShowingEndNote = false
            return
        }
        let trimmed = endNoteDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        var final = ended
        if !trimmed.isEmpty {
            let now = Date()
            final = replacing(
                ended,
                pausedAt: ended.pausedAt,
                pausedDuration: ended.pausedDuration,
                endedAt: ended.endedAt,
                note: trimmed,
                updatedAt: now
            )
            replace(final)
            WatchSyncBridge.shared.pushSession(final)
        }
        justEnded = nil
        endNoteDraft = ""
        isShowingEndNote = false
    }

    func deepDeadline(of dto: WatchSyncSessionDTO) -> Date? {
        guard dto.isDeepMode, let target = dto.targetDuration else { return nil }
        return dto.startedAt.addingTimeInterval(target + dto.pausedDuration)
    }

    // MARK: - Sync apply

    private func apply(_ snapshot: WatchSyncSnapshot) {
        // 乱序/延迟到达的旧快照不得覆盖更新的状态。
        guard snapshot.generatedAt >= (snapshotGeneratedAt ?? .distantPast) else { return }
        projects = snapshot.projects
        selectedProjectId = snapshot.selectedProjectId ?? selectedProjectId
        themeId = snapshot.themeId
        isProUnlocked = snapshot.isProUnlocked
        yearlyActiveDays = snapshot.yearlyActiveDays
        yearlyTotalSeconds = snapshot.yearlyTotalSeconds
        yearlyDailyMinutes = snapshot.yearlyDailyMinutes
        snapshotGeneratedAt = snapshot.generatedAt

        var incoming = snapshot.recentSessions
        if let active = snapshot.activeSession { incoming.append(active) }
        applyMerged(incoming: incoming)
        persist()
    }

    private func applyIncoming(_ dto: WatchSyncSessionDTO) {
        applyMerged(incoming: [dto])
        persist()
    }

    private func applyMerged(incoming: [WatchSyncSessionDTO]) {
        let result = SessionSyncMerge.merge(local: sessions, incoming: incoming)
        sessions = result.merged
        trimSessions()
    }

    // MARK: - Helpers

    private func closeOpenSessions(at now: Date, except keep: UUID?) {
        for open in sessions.filter({ $0.isOpenAndAlive && $0.id != keep }) {
            let extraPause = open.pausedAt.map { max(0, now.timeIntervalSince($0)) } ?? 0
            let closed = replacing(
                open,
                pausedAt: nil,
                pausedDuration: open.pausedDuration + extraPause,
                endedAt: now,
                note: open.focusNote,
                updatedAt: now
            )
            replace(closed)
            WatchSyncBridge.shared.pushSession(closed)
        }
    }

    private func replacing(
        _ dto: WatchSyncSessionDTO,
        pausedAt: Date?,
        pausedDuration: TimeInterval,
        endedAt: Date?,
        note: String?,
        updatedAt: Date
    ) -> WatchSyncSessionDTO {
        WatchSyncSessionDTO(
            id: dto.id,
            projectId: dto.projectId,
            startedAt: dto.startedAt,
            endedAt: endedAt,
            pausedAt: pausedAt,
            pausedDuration: pausedDuration,
            isDeepMode: dto.isDeepMode,
            targetDuration: dto.targetDuration,
            focusNote: note,
            updatedAt: updatedAt,
            isDeleted: dto.isDeleted
        )
    }

    private func replace(_ dto: WatchSyncSessionDTO) {
        if let index = sessions.firstIndex(where: { $0.id == dto.id }) {
            sessions[index] = dto
        } else {
            sessions.insert(dto, at: 0)
        }
    }

    private func trimSessions() {
        let sorted = sessions.sorted { lhs, rhs in
            if lhs.startedAt != rhs.startedAt { return lhs.startedAt > rhs.startedAt }
            return lhs.id.uuidString < rhs.id.uuidString
        }
        let keptOpen = sorted.filter(\.isOpenAndAlive)
        let keptClosed = sorted.filter { !$0.isOpenAndAlive }.prefix(60)
        sessions = (keptOpen + keptClosed).sorted { lhs, rhs in
            if lhs.startedAt != rhs.startedAt { return lhs.startedAt > rhs.startedAt }
            return lhs.id.uuidString < rhs.id.uuidString
        }
    }

    private static func practiceSession(from dto: WatchSyncSessionDTO) -> PracticeSession {
        let pausedDuration = max(0, dto.pausedDuration)
        let accumulated: TimeInterval
        let lastResumedAt: Date?
        if let endedAt = dto.endedAt {
            accumulated = max(0, endedAt.timeIntervalSince(dto.startedAt) - pausedDuration)
            lastResumedAt = nil
        } else if let pausedAt = dto.pausedAt {
            accumulated = max(0, pausedAt.timeIntervalSince(dto.startedAt) - pausedDuration)
            lastResumedAt = nil
        } else {
            accumulated = 0
            lastResumedAt = dto.startedAt.addingTimeInterval(pausedDuration)
        }
        return PracticeSession(
            id: dto.id,
            projectId: dto.projectId,
            startedAt: dto.startedAt,
            endedAt: dto.endedAt,
            accumulatedSeconds: accumulated,
            lastResumedAt: lastResumedAt,
            note: dto.focusNote,
            focus: dto.focusNote,
            deepMode: dto.isDeepMode,
            plannedMinutes: dto.targetDuration.map { Int($0 / 60) },
            createdAt: dto.startedAt
        )
    }

    // MARK: - Deadline notification

    private func scheduleDeadline(projectName: String, minutes: Int, at deadline: Date) {
        let interval = deadline.timeIntervalSinceNow
        guard interval > 1 else { return }
        let identifier = Self.notificationID
        Task { @MainActor in
            let center = UNUserNotificationCenter.current()
            guard (try? await center.requestAuthorization(options: [.alert])) == true else { return }
            let content = UNMutableNotificationContent()
            content.title = String(localized: "Deep Mode complete")
            content.body = String(localized: "\(minutes) min on \(projectName). Logged to your record.")
            content.sound = nil
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
            let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
            try? await center.add(request)
        }
    }

    private func cancelDeadline() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [Self.notificationID])
        center.removeDeliveredNotifications(withIdentifiers: [Self.notificationID])
    }

    // MARK: - Persistence

    private var defaults: UserDefaults {
        UserDefaults(suiteName: Self.appGroup) ?? .standard
    }

    private func loadCache() {
        guard let data = defaults.data(forKey: Self.defaultsKey),
              let cache = try? JSONDecoder().decode(Cache.self, from: data) else {
            return
        }
        projects = cache.projects
        sessions = cache.sessions
        selectedProjectId = cache.selectedProjectId
        themeId = cache.themeId
        isProUnlocked = cache.isProUnlocked
        snapshotGeneratedAt = cache.snapshotGeneratedAt
        yearlyActiveDays = cache.yearlyActiveDays
        yearlyTotalSeconds = cache.yearlyTotalSeconds
        yearlyDailyMinutes = cache.yearlyDailyMinutes ?? []
        lastDeepMinutes = min(180, max(15, cache.lastDeepMinutes))
        trimSessions()
    }

    private func persist() {
        let cache = Cache(
            projects: projects,
            sessions: sessions,
            selectedProjectId: selectedProjectId,
            themeId: themeId,
            isProUnlocked: isProUnlocked,
            snapshotGeneratedAt: snapshotGeneratedAt,
            yearlyActiveDays: yearlyActiveDays,
            yearlyTotalSeconds: yearlyTotalSeconds,
            yearlyDailyMinutes: yearlyDailyMinutes,
            lastDeepMinutes: lastDeepMinutes
        )
        if let data = try? JSONEncoder().encode(cache) {
            defaults.set(data, forKey: Self.defaultsKey)
        }
    }

    // MARK: - CI 截图种子

    /// CI Watch 截图走查的演示态：只在 `-uiTestSeed` 启动参数下生效，正常启动直接返回。
    ///
    /// 手表端数据本来是 iPhone 推来的快照，模拟器里没有配对手机可推，所以读盘后直接补一份
    /// 与 iPhone 端 `AppModel.seedDemoDataIfNeeded` 同构的项目与会话（同为 Piano / Language），
    /// 两端商店图讲的才是同一个故事。`-uiTestDeepActive` 再额外挂一条进行中的 Deep Mode
    /// 会话——计时页要单独一次启动才拍得到：一旦有活会话，Home 页就换成计时器而不是表盘。
    private func seedForUITestsIfNeeded() {
        let arguments = ProcessInfo.processInfo.arguments
        guard arguments.contains("-uiTestSeed"), projects.isEmpty else { return }

        let cal = Calendar.current
        let now = Date()
        let today = cal.startOfDay(for: now)
        let pianoID = UUID(uuidString: "0FDE0000-0000-0000-0000-000000000001")!
        let languageID = UUID(uuidString: "0FDE0000-0000-0000-0000-000000000002")!
        projects = [
            WatchSyncProjectDTO(id: pianoID, name: "Piano", accentId: "glacier", isArchived: false,
                                sortOrder: 0, updatedAt: now, totalSeconds: 41 * 3600),
            WatchSyncProjectDTO(id: languageID, name: "Language", accentId: "clay", isArchived: false,
                                sortOrder: 1, updatedAt: now, totalSeconds: 18 * 3600),
        ]

        // 与 iPhone 种子同一组时长曲线：钢琴近 25 天 18 次（晚上），语言近 9 天 7 次（早上）。
        let pianoMinutes: [TimeInterval] = [95, 62, 0, 48, 80, 0, 35, 90, 55, 0, 72, 41, 63, 0, 88, 30, 58, 76, 0, 44, 66, 0, 52, 81, 47]
        let languageMinutes: [TimeInterval] = [40, 0, 65, 30, 0, 55, 0, 48, 72]
        var seeded: [WatchSyncSessionDTO] = []
        for (pattern, projectID, hour) in [(pianoMinutes, pianoID, 20), (languageMinutes, languageID, 9)] {
            for (offset, minutes) in pattern.enumerated() where minutes > 0 {
                guard let day = cal.date(byAdding: .day, value: -offset, to: today),
                      let start = cal.date(bySettingHour: hour, minute: 30, second: 0, of: day) else { continue }
                seeded.append(WatchSyncSessionDTO(
                    id: UUID(),
                    projectId: projectID,
                    startedAt: start,
                    endedAt: start.addingTimeInterval(minutes * 60),
                    isDeepMode: minutes >= 60,
                    targetDuration: minutes >= 60 ? minutes * 60 : nil,
                    updatedAt: start
                ))
            }
        }
        sessions = seeded
        selectedProjectId = pianoID
        isProUnlocked = true
        // 水位线压到现在：项目累计只取 DTO.totalSeconds，同步药丸显示「已同步」而非待上传。
        snapshotGeneratedAt = now
        yearlyActiveDays = Set(seeded.map { cal.startOfDay(for: $0.startedAt) }).count
        yearlyTotalSeconds = seeded.reduce(0) { sum, dto in
            guard let end = dto.endedAt else { return sum }
            return sum + end.timeIntervalSince(dto.startedAt)
        }
        lastDeepMinutes = 45

        if arguments.contains("-uiTestDeepActive") {
            let started = now.addingTimeInterval(-42 * 60)
            sessions.append(WatchSyncSessionDTO(
                id: UUID(),
                projectId: pianoID,
                startedAt: started,
                isDeepMode: true,
                targetDuration: 60 * 60,
                updatedAt: started
            ))
        }
    }
}
