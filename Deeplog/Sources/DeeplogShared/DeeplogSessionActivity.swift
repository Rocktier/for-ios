import ActivityKit
import Foundation

/// Deep Mode / 会话 Live Activity 的属性（App 与 Widget 扩展共享源文件）。
/// 计时渲染用 Text(timerInterval:) 自走，ContentState 只带锚点数据。
public struct DeeplogSessionAttributes: ActivityAttributes, Sendable {
    public struct ContentState: Codable, Hashable, Sendable {
        /// 已完成段的累计秒数。
        public var accumulatedSeconds: TimeInterval
        /// 当前运行段起点（nil = 已暂停）。
        public var lastResumedAt: Date?
        /// Deep Mode：是否已中断（离开 App）。
        public var interrupted: Bool
        /// 会话已结束（锁屏停留一张回顾卡，而不是瞬间消失）。
        public var finished: Bool

        public init(
            accumulatedSeconds: TimeInterval,
            lastResumedAt: Date?,
            interrupted: Bool = false,
            finished: Bool = false
        ) {
            self.accumulatedSeconds = accumulatedSeconds
            self.lastResumedAt = lastResumedAt
            self.interrupted = interrupted
            self.finished = finished
        }
    }

    public var projectTitle: String
    public var focus: String?
    public var deepMode: Bool
    /// Deep Mode 承诺时长（分钟）；nil = 普通会话。
    public var plannedMinutes: Int?
    public var startedAt: Date

    public init(projectTitle: String, focus: String?, deepMode: Bool, plannedMinutes: Int?, startedAt: Date) {
        self.projectTitle = projectTitle
        self.focus = focus
        self.deepMode = deepMode
        self.plannedMinutes = plannedMinutes
        self.startedAt = startedAt
    }
}
