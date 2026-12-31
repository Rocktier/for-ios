import Foundation

public struct SessionMergeResult: Sendable, Equatable {
    public let merged: [WatchSyncSessionDTO]
    /// 被新开计时自动截断收口的旧开放会话 id（确定性合并规则的副产物，需同步回另一台设备）。
    public let autoClosedOlderActiveIds: [UUID]

    public init(merged: [WatchSyncSessionDTO], autoClosedOlderActiveIds: [UUID]) {
        self.merged = merged
        self.autoClosedOlderActiveIds = autoClosedOlderActiveIds
    }
}

/// Watch ↔ iPhone 会话离线合并的纯函数引擎（WATCH-SPEC §4.2）。
///
/// 全部规则确定性、无副作用、交换律成立：
/// `merge(local: A, incoming: B) == merge(local: B, incoming: A)`。
public enum SessionSyncMerge {
    public static func merge(
        local: [WatchSyncSessionDTO],
        incoming: [WatchSyncSessionDTO]
    ) -> SessionMergeResult {
        var byId: [UUID: WatchSyncSessionDTO] = [:]
        byId.reserveCapacity(local.count + incoming.count)
        for dto in local {
            mergeInto(&byId, dto)
        }
        for dto in incoming {
            mergeInto(&byId, dto)
        }

        // 全局单活跃计时不变量：最多保留 1 条 endedAt == nil && !isDeleted。
        var merged = Array(byId.values)
        let activeIDs = merged.indices.filter { merged[$0].isOpenAndAlive }
        var autoClosedIDs: [UUID] = []

        if activeIDs.count > 1 {
            // 保留 startedAt 最新的一条；并列时按 updatedAt / 较小 id 确定性决胜。
            let newestIndex = activeIDs.max { lhs, rhs in
                let l = merged[lhs]
                let r = merged[rhs]
                if l.startedAt != r.startedAt { return l.startedAt < r.startedAt }
                if l.updatedAt != r.updatedAt { return l.updatedAt < r.updatedAt }
                return l.id.uuidString > r.id.uuidString
            }!
            let newest = merged[newestIndex]

            for idx in activeIDs where idx != newestIndex {
                let older = merged[idx]
                var newEndedAt: Date
                if older.startedAt >= newest.startedAt {
                    newEndedAt = max(older.startedAt, older.updatedAt)
                } else {
                    newEndedAt = newest.startedAt
                }
                // 暂停态的旧表：封口时刻不得早于暂停点，暂停之后的静止段全部计入暂停时长，
                // 否则那段「停着没练」会被算成有效工时。
                if let pausedAt = older.pausedAt {
                    newEndedAt = max(newEndedAt, pausedAt)
                }
                let extraPause = older.pausedAt.map { max(0, newEndedAt.timeIntervalSince($0)) } ?? 0
                merged[idx] = WatchSyncSessionDTO(
                    id: older.id,
                    projectId: older.projectId,
                    startedAt: older.startedAt,
                    endedAt: newEndedAt,
                    pausedAt: nil,
                    pausedDuration: older.pausedDuration + extraPause,
                    isDeepMode: older.isDeepMode,
                    targetDuration: older.targetDuration,
                    focusNote: older.focusNote,
                    updatedAt: max(older.updatedAt, newEndedAt),
                    isDeleted: older.isDeleted
                )
                autoClosedIDs.append(older.id)
            }
        }

        // 输出顺序必须确定，否则交换律在数组层不成立。
        merged.sort { lhs, rhs in
            if lhs.startedAt != rhs.startedAt { return lhs.startedAt > rhs.startedAt }
            return lhs.id.uuidString < rhs.id.uuidString
        }
        autoClosedIDs.sort { $0.uuidString < $1.uuidString }
        return SessionMergeResult(merged: merged, autoClosedOlderActiveIds: autoClosedIDs)
    }

    private static func mergeInto(_ byId: inout [UUID: WatchSyncSessionDTO], _ incoming: WatchSyncSessionDTO) {
        guard let existing = byId[incoming.id] else {
            byId[incoming.id] = incoming
            return
        }
        byId[incoming.id] = mergePair(existing, incoming)
    }

    /// 同 id 两条版本合并（规则 1）。
    private static func mergePair(
        _ a: WatchSyncSessionDTO,
        _ b: WatchSyncSessionDTO
    ) -> WatchSyncSessionDTO {
        if a == b { return a }

        // 1. Tombstone：删除侧 updatedAt >= 另一侧 → tombstone 胜出，永不复活。
        if a.isDeleted || b.isDeleted {
            if a.isDeleted && b.isDeleted {
                if a.updatedAt != b.updatedAt {
                    return a.updatedAt > b.updatedAt ? a : b
                }
                return deterministicBetter(a, b) ? a : b
            }
            let deleted = a.isDeleted ? a : b
            let alive = a.isDeleted ? b : a
            if deleted.updatedAt >= alive.updatedAt {
                return deleted
            }
            return alive
        }

        // 2. 已结束态永远胜出正在进行的旧快照，即便 open 侧 updatedAt 更新。
        let aEnded = a.endedAt != nil
        let bEnded = b.endedAt != nil
        if aEnded != bEnded {
            return aEnded ? a : b
        }

        // 3. 同状态取 updatedAt 较新者；完全相等时按确定性字段决胜。
        if a.updatedAt != b.updatedAt {
            return a.updatedAt > b.updatedAt ? a : b
        }
        return deterministicBetter(a, b) ? a : b
    }

    /// 确定性严格全序：返回 true 表示 a 应胜出。与入参顺序无关，保证交换律。
    private static func deterministicBetter(
        _ a: WatchSyncSessionDTO,
        _ b: WatchSyncSessionDTO
    ) -> Bool {
        if (a.endedAt != nil) != (b.endedAt != nil) { return a.endedAt != nil }
        let aHasNote = !(a.focusNote?.isEmpty ?? true)
        let bHasNote = !(b.focusNote?.isEmpty ?? true)
        if aHasNote != bHasNote { return aHasNote }
        if let aNote = a.focusNote, let bNote = b.focusNote {
            if aNote != bNote { return aNote > bNote }
        } else if (a.focusNote != nil) != (b.focusNote != nil) {
            // nil 与空串必须分出严格先后，否则同字段不同值会按入参顺序决胜、破坏交换律。
            return a.focusNote != nil
        }
        if a.id.uuidString != b.id.uuidString { return a.id.uuidString < b.id.uuidString }
        if a.isDeleted != b.isDeleted { return a.isDeleted }
        if a.projectId != b.projectId { return a.projectId.uuidString < b.projectId.uuidString }
        if a.startedAt != b.startedAt { return a.startedAt < b.startedAt }
        if a.endedAt != b.endedAt { return (a.endedAt ?? .distantPast) > (b.endedAt ?? .distantPast) }
        if a.pausedAt != b.pausedAt { return (a.pausedAt ?? .distantPast) > (b.pausedAt ?? .distantPast) }
        if a.pausedDuration != b.pausedDuration { return a.pausedDuration > b.pausedDuration }
        if a.isDeepMode != b.isDeepMode { return a.isDeepMode }
        if a.targetDuration != b.targetDuration { return (a.targetDuration ?? -1) > (b.targetDuration ?? -1) }
        return false
    }
}
