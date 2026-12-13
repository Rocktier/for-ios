import Foundation

/// 补录 / 微调一条会话时可能犯的错。
///
/// 之所以放在 Core 而不是散在 View 里：这几个判断是**数据正确性的唯一守门人**，
/// 补录和编辑两条路径都要走同一套规则，且必须能被单测直接钉住。
public enum SessionEditIssue: Equatable, Sendable {
    /// 结束不晚于开始——零长度或倒挂。
    case endNotAfterStart
    /// 结束时间落在未来。补录记的是**已经发生**的练习，未来时段是在编数据。
    case endInFuture
    /// 单条超过上限。手滑把「1 小时」记成「10 小时」很常见，超过一天的一定是误输入。
    case durationTooLong(maxHours: Int)

    /// 对应 `Localizable.xcstrings` 里的词条 key（UI 直接拿去查译文）。
    public var messageKey: String {
        switch self {
        case .endNotAfterStart: return "End must be after start"
        case .endInFuture: return "End can't be in the future"
        case .durationTooLong(let maxHours): return "Sessions can be at most %lld hours"
        }
    }
}

/// 会话时间范围的校验规则。
public enum SessionEditing {
    /// 单条会话时长上限（小时）。超过它在物理上可能，在产品上一定是误输入。
    public static let maxDurationHours = 24

    /// 允许的时钟误差：设备时间比真实时间快几十秒很常见，
    /// 补录「刚刚结束」的一小时会话时不该因为这个被拦下。
    public static let futureTolerance: TimeInterval = 60

    /// 返回 nil 表示这组起止时间可以落库。
    public static func validate(start: Date, end: Date, now: Date) -> SessionEditIssue? {
        guard end > start else { return .endNotAfterStart }
        guard end <= now.addingTimeInterval(futureTolerance) else { return .endInFuture }
        guard end.timeIntervalSince(start) <= Double(maxDurationHours) * 3600 else {
            return .durationTooLong(maxHours: maxDurationHours)
        }
        return nil
    }

    /// 校验「只改时长」这条路径：保留 start，用新的时长推 end。
    ///
    /// 编辑历史会话时用户往往想的是「这条应该是 90 分钟」，而不是改墙钟时间。
    public static func end(start: Date, minutes: Int) -> Date {
        start.addingTimeInterval(Double(max(minutes, 1)) * 60)
    }
}
