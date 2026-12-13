import Foundation

/// 投入里程碑：累计小时数跨过阈值时，说一句话，一次。
///
/// 刻意不做徽章墙、不做进度条、不做「还差 3 小时解锁」。
/// 理由写在 `docs/plans/2026-12-01-deeplog-v1.2-experience-plan.md` 的「明确不做」：
/// 一旦沉淀成可收集的成就系统，用户就会开始为了凑徽章练，记录也就不再可信。
public enum Milestone {
    /// 阈值取「整数感」的档位。10 小时起——比 1 小时有意义，又不至于让人永远碰不到。
    public static let thresholds: [Double] = [10, 25, 50, 100, 250, 500, 1000, 2500, 5000]

    /// 本次会话让累计小时数**首次跨过**的阈值。
    ///
    /// - 严格跨过：区间是 `(previousHours, currentHours]`，所以刚好停在 100.000 也算跨过，
    ///   但下次再从 100 往上算不会重复报 100。
    /// - 一次跨两档（例如手动补录一整段时间）返回较高的那档：用户看到的是"现在到了哪"，
    ///   而不是被连续弹两条。
    /// - 时长为 0 或倒退回走（编辑会话改短）返回 nil——那不是"达成"，是数据被改小了。
    public static func crossed(previousHours: Double, currentHours: Double) -> Double? {
        guard currentHours > previousHours else { return nil }
        return thresholds.last { $0 > previousHours && $0 <= currentHours }
    }

    /// 里程碑那一行文案。陈述，不祝贺，不催下一次。
    ///
    /// 整句完整（不拼半句），译文才能重排语序；`amount` 是已按 locale 分组的数字串，
    /// 所以占位符是 `%@` 而不是 `%lld`。英文输出与改动前逐字相同。
    public static func line(for hours: Double) -> String {
        let amount = amountText(hours)

        switch hours {
        case ..<25:
            return String(localized: "\(amount) hours. The hardest part is behind you.")
        case ..<50:
            return String(localized: "\(amount) hours. This is turning into a practice.")
        case ..<100:
            return String(localized: "\(amount) hours. Not a streak — a habit you built.")
        case ..<250:
            return String(localized: "\(amount) hours. That's not a streak — that's a body of work.")
        case ..<500:
            return String(localized: "\(amount) hours. Fewer people get this far than you'd guess.")
        case ..<1000:
            return String(localized: "\(amount) hours. Deep water now.")
        default:
            return String(localized: "\(amount) hours. You stopped counting a while ago.")
        }
    }

    /// 1000 → "1,000"。用当前 locale 的分组符，跟 App 其它数字保持一致。
    private static func amountText(_ hours: Double) -> String {
        let rounded = Int(hours.rounded())
        return rounded.formatted()
    }
}
