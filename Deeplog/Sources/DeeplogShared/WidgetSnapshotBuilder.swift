import Foundation
import WidgetKit
import DeeplogCore
import DeeplogData

/// App 主进程与 Widget / ControlWidget / AppIntents 扩展进程共用的唯一快照写入器。
/// 彻底消除 1.9 中「Intent 写完 SwiftData 后调 reloadAllTimelines()，但 App Group 的
/// widgetSnapshot 从未更新」导致桌面组件状态断层的问题。
enum WidgetSnapshotBuilder {
    static let snapshotKey = "widgetSnapshot"

    /// 直接根据内存中的项目与会话重建并落盘到 App Group（AppModel 调用）。
    @discardableResult
    static func persist(
        projects: [Project],
        sessions: [PracticeSession],
        preferredProjectId: UUID? = nil,
        calendar: Calendar = .current,
        now: Date = Date()
    ) -> WidgetSnapshot? {
        guard let snapshot = WidgetSnapshot.build(
            projects: projects,
            sessions: sessions,
            preferredProjectId: preferredProjectId,
            calendar: calendar,
            now: now
        ) else {
            return nil
        }
        write(snapshot)
        return snapshot
    }

    /// 从共享 SwiftDataRepository 读取最新真相、重建快照并写入 App Group（AppIntents 调用）。
    @discardableResult
    static func rebuildAndPersist(
        from repository: SwiftDataRepository,
        preferredProjectId: UUID? = nil,
        calendar: Calendar = .current,
        now: Date = Date()
    ) async -> WidgetSnapshot? {
        guard let projects = try? await repository.allProjects(),
              let sessions = try? await repository.allSessions()
        else { return nil }
        return persist(
            projects: projects,
            sessions: sessions,
            preferredProjectId: preferredProjectId,
            calendar: calendar,
            now: now
        )
    }

    private static func write(_ snapshot: WidgetSnapshot) {
        guard let defaults = UserDefaults(suiteName: Persistence.appGroupID),
              let data = try? JSONEncoder().encode(snapshot)
        else { return }
        defaults.set(data, forKey: snapshotKey)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
