import Foundation
import WatchConnectivity
import DeeplogCore

/// iPhone ↔ Apple Watch 离线同步桥（WATCH-SPEC §4.1）。
///
/// 三通道分工：
/// - `updateApplicationContext`：整份 `WatchSyncSnapshot`（覆盖式最新态）；
/// - `transferUserInfo`：单条 `WatchSyncSessionDTO`（FIFO 离线队列，永不丢）；
/// - `sendMessage`：双端同亮屏时的实时通道，失败静默降级到 `transferUserInfo`。
///
/// 本文件同时编进 iPhone App / Widget 与 Watch App，不依赖 UIKit/ActivityKit。
public final class WatchSyncBridge: NSObject, @unchecked Sendable {
    public static let shared = WatchSyncBridge()

    private static let snapshotKey = "deeplog.watch.snapshot"
    private static let sessionKey = "deeplog.watch.session"

    private let lock = NSLock()
    private var snapshotHandler: (@Sendable (WatchSyncSnapshot) -> Void)?
    private var sessionHandler: (@Sendable (WatchSyncSessionDTO) -> Void)?
    private var activationHandler: (@Sendable () -> Void)?
    private var activating = false

    private override init() {
        super.init()
    }

    private var session: WCSession? {
        WCSession.isSupported() ? WCSession.default : nil
    }

    // MARK: - Handlers

    public func setSnapshotHandler(_ handler: (@Sendable (WatchSyncSnapshot) -> Void)?) {
        lock.lock()
        snapshotHandler = handler
        lock.unlock()
    }

    public func setSessionHandler(_ handler: (@Sendable (WatchSyncSessionDTO) -> Void)?) {
        lock.lock()
        sessionHandler = handler
        lock.unlock()
    }

    /// 通道激活后回调（用于 iPhone 首次推送整份快照）。
    public func setActivationHandler(_ handler: (@Sendable () -> Void)?) {
        lock.lock()
        activationHandler = handler
        lock.unlock()
    }

    // MARK: - Lifecycle

    public func activate() {
        guard let session else { return }
        if session.activationState == .activated {
            lock.lock()
            let handler = activationHandler
            lock.unlock()
            handler?()
            return
        }
        lock.lock()
        if activating {
            lock.unlock()
            return
        }
        activating = true
        lock.unlock()
        session.delegate = self
        session.activate()
    }

    // MARK: - Push

    /// 推送整份快照（覆盖式最新态）。未激活时静默跳过，不影响主流程。
    public func pushSnapshot(_ snapshot: WatchSyncSnapshot) {
        guard let session, session.activationState == .activated else { return }
        #if os(iOS)
        guard session.isPaired, session.isWatchAppInstalled else { return }
        #endif
        guard let context = applicationContext(for: snapshot) else { return }
        do {
            try session.updateApplicationContext(context)
        } catch {
            // applicationContext 失败不降级到 userInfo：快照是覆盖式最新态，
            // 走 FIFO 只会把旧状态按序重放。由下一次推送重新同步。
        }
    }

    /// applicationContext 上限约 64KB：超限时按从旧到新裁剪 `recentSessions` 后重试。
    private func applicationContext(for snapshot: WatchSyncSnapshot) -> [String: Any]? {
        let budget = 60 * 1024
        var candidate = snapshot
        if let data = try? JSONEncoder().encode(candidate), data.count <= budget {
            return [Self.snapshotKey: data]
        }
        var sessions = snapshot.recentSessions
        while !sessions.isEmpty {
            sessions.removeLast()
            candidate = WatchSyncSnapshot(
                schemaVersion: snapshot.schemaVersion,
                generatedAt: snapshot.generatedAt,
                selectedProjectId: snapshot.selectedProjectId,
                themeId: snapshot.themeId,
                isProUnlocked: snapshot.isProUnlocked,
                projects: snapshot.projects,
                activeSession: snapshot.activeSession,
                recentSessions: sessions,
                yearlyActiveDays: snapshot.yearlyActiveDays,
                yearlyTotalSeconds: snapshot.yearlyTotalSeconds,
                yearlyDailyMinutes: snapshot.yearlyDailyMinutes
            )
            if let data = try? JSONEncoder().encode(candidate), data.count <= budget {
                return [Self.snapshotKey: data]
            }
        }
        return nil
    }

    /// 推送单条会话大小（含删除 tombstone）。同亮屏走实时消息，失败/不可达走离线 FIFO。
    public func pushSession(_ dto: WatchSyncSessionDTO) {
        guard let session, session.activationState == .activated else { return }
        #if os(iOS)
        guard session.isPaired, session.isWatchAppInstalled else { return }
        #endif
        guard let data = try? JSONEncoder().encode(dto) else { return }
        let payload: [String: Any] = [Self.sessionKey: data]
        if session.isReachable {
            session.sendMessage(payload, replyHandler: nil) { [weak self] _ in
                self?.transferSession(data: data)
            }
        } else {
            transferSession(data: data)
        }
    }

    private func transferSession(data: Data) {
        guard let session, session.activationState == .activated else { return }
        session.transferUserInfo([Self.sessionKey: data])
    }

    // MARK: - Receive

    private func receive(_ dictionary: [String: Any]) {
        if let data = dictionary[Self.snapshotKey] as? Data {
            if let snapshot = try? JSONDecoder().decode(WatchSyncSnapshot.self, from: data) {
                lock.lock()
                let handler = snapshotHandler
                lock.unlock()
                handler?(snapshot)
                return
            }
        }
        if let kind = dictionary["kind"] as? String, kind == Self.snapshotKey,
           let data = dictionary[Self.sessionKey] as? Data,
           let snapshot = try? JSONDecoder().decode(WatchSyncSnapshot.self, from: data) {
            lock.lock()
            let handler = snapshotHandler
            lock.unlock()
            handler?(snapshot)
            return
        }
        if let data = dictionary[Self.sessionKey] as? Data,
           let dto = try? JSONDecoder().decode(WatchSyncSessionDTO.self, from: data) {
            lock.lock()
            let handler = sessionHandler
            lock.unlock()
            handler?(dto)
        }
    }
}

extension WatchSyncBridge: WCSessionDelegate {
    public func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        // 无论激活成败都释放 activating，否则失败后 activate() 永远被守卫挡住。
        lock.lock()
        activating = false
        let handler = activationHandler
        lock.unlock()
        guard activationState == .activated else { return }
        // 激活后立即拉取一次对方最近一次 context，冷启动零延迟恢复。
        receive(session.receivedApplicationContext)
        handler?()
    }

    #if os(iOS)
    public func sessionDidBecomeInactive(_ session: WCSession) {}

    public func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }
    #endif

    public func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        receive(applicationContext)
    }

    public func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        receive(userInfo)
    }

    public func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        receive(message)
    }

    public func session(
        _ session: WCSession,
        didReceiveMessage message: [String: Any],
        replyHandler: @escaping ([String: Any]) -> Void
    ) {
        receive(message)
        replyHandler([:])
    }
}
