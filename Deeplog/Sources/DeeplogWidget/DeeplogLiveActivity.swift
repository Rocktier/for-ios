import ActivityKit
import SwiftUI
import WidgetKit
import DeeplogUI

/// Widget 扩展入口：桌面小组件 + Deep Mode / 会话 Live Activity（锁屏与灵动岛）
/// + 控制中心按钮（iOS 18 起）。
@main
struct DeeplogWidgetBundle: WidgetBundle {
    var body: some Widget {
        DeeplogWidget()
        DeeplogSessionActivityWidget()
        // 控制中心架构 iOS 18 才有；deployment target 仍是 17.0，所以在这里分叉
        if #available(iOS 18.0, *) {
            DeeplogSessionControl()
        }
    }
}

/// Deep Mode Live Activity：
/// 普通会话显示正计时（自动走秒）；Deep Mode 显示承诺倒计时，中断态如实标记；
/// 结束后锁屏停留一张回顾卡（`.default` 收尾），不是瞬间消失。
struct DeeplogSessionActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: DeeplogSessionAttributes.self) { context in
            // 锁屏 / StandBy 视图（同一份纯值视图，iOS 18 起按 activityFamily 切排布）
            SessionLockCard(attributes: context.attributes, state: context.state)
                .activityBackgroundTint(Color(red: 0.08, green: 0.08, blue: 0.08).opacity(0.55))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context -> DynamicIsland in
            let theme = WidgetTheme.resolved(for: .dark)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: self.iconName(context.attributes, finished: context.state.finished))
                        .font(.title2)
                        .foregroundStyle(theme.accent)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(spacing: 2) {
                        Text(context.attributes.projectTitle)
                            .font(.headline)
                            .lineLimit(1)
                        if let focus = context.attributes.focus, !focus.isEmpty, !context.state.finished {
                            Text(focus)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    timerText(attributes: context.attributes, state: context.state)
                        .font(.title2.monospacedDigit())
                        .multilineTextAlignment(.trailing)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    // 普通会话没什么可说的，只在 Deep Mode / 完成态补一行
                    if context.attributes.deepMode || context.state.finished {
                        Text(self.statusLine(context))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            } compactLeading: {
                Image(systemName: self.iconName(context.attributes, finished: context.state.finished))
                    .foregroundStyle(theme.accent)
            } compactTrailing: {
                timerText(attributes: context.attributes, state: context.state)
                    .font(.caption2.monospacedDigit())
                    .multilineTextAlignment(.trailing)
            } minimal: {
                // 最小态：时间比图标有用——这是唯一能看到进度的位置
                timerText(attributes: context.attributes, state: context.state)
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(theme.accent)
            }
        }
    }

    private func iconName(_ attributes: DeeplogSessionAttributes, finished: Bool) -> String {
        if finished { return "checkmark.circle.fill" }
        return attributes.deepMode ? "dial.medium" : "circle.inset.filled"
    }

    /// 状态行：完成 > 中断 > 承诺说明。
    /// 返回值是 String（Text(String) 原文直出），所以每句都得在这里显式查表。
    private func statusLine(_ context: ActivityViewContext<DeeplogSessionAttributes>) -> String {
        let state = context.state
        if state.finished { return String(localized: "Saved to your record") }
        guard context.attributes.deepMode else { return String(localized: "Running") }
        if state.interrupted { return String(localized: "Interrupted · you left the app") }
        let minutes = context.attributes.plannedMinutes ?? 0
        return String(localized: "Deep Mode · \(minutes) min commitment")
    }
}

/// 自动走秒的计时文本：
/// - 已结束：静态总时长（回顾卡）
/// - Deep Mode：承诺倒计时（resumedAt + 剩余）
/// - 普通会话：正计时
///
/// ⚠️ 区间必须保证 lowerBound <= upperBound。扩展拿到的 state 可能已经过期
/// （例如承诺时刻已过、或系统延迟渲染），`Date()...end` 一旦倒序就是
/// `Fatal error: Range requires lowerBound <= upperBound`——挂的是扩展进程，
/// 灵动岛和锁屏卡片会当场消失。所以两个方向都要钳制。
private func timerText(
    attributes: DeeplogSessionAttributes,
    state: DeeplogSessionAttributes.ContentState
) -> Text {
    let now = Date()
    if state.finished {
        return clockText(state.accumulatedSeconds)
    }
    guard let resumed = state.lastResumedAt else {
        return clockText(state.accumulatedSeconds)
    }
    if attributes.deepMode, let minutes = attributes.plannedMinutes {
        let end = resumed.addingTimeInterval(TimeInterval(minutes * 60) - state.accumulatedSeconds)
        return Text(timerInterval: now...max(end, now), countsDown: true)
    }
    return Text(timerInterval: min(resumed, now)...now, countsDown: false)
}

/// Widget 扩展内不可用 App 主 target 的 Format；最小复刻。
private func clockText(_ seconds: TimeInterval) -> Text {
    let s = max(0, Int(seconds))
    let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
    let str: String
    if h > 0 {
        str = String(format: "%d:%02d:%02d", h, m, sec)
    } else {
        str = String(format: "%02d:%02d", m, sec)
    }
    return Text(str)
}

/// 把 ActivityKit 的 context 翻成共享视图要的纯值，再交给 `SessionGlanceView`。
/// iOS 18 起 Live Activity 会出现在 StandBy（横放床头），那里的家族是 `.medium`，
/// 排布应换成「数字居中放大」；iOS 17 只有锁屏那一种。
private func makeGlance(
    attributes: DeeplogSessionAttributes,
    state: DeeplogSessionAttributes.ContentState
) -> SessionGlance {
    SessionGlance(
        projectTitle: attributes.projectTitle,
        focus: attributes.focus,
        isFinished: state.finished,
        isDeepMode: attributes.deepMode,
        isInterrupted: state.interrupted,
        isPaused: state.lastResumedAt == nil,
        plannedMinutes: attributes.plannedMinutes
    )
}

private struct SessionLockCard: View {
    let attributes: DeeplogSessionAttributes
    let state: DeeplogSessionAttributes.ContentState
    private let theme = WidgetTheme.resolved(for: .dark)

    var body: some View {
        Group {
            if #available(iOS 18.0, *) {
                StandByAwareGlanceCard(attributes: attributes, state: state, theme: theme)
            } else {
                SessionGlanceView(
                    glance: makeGlance(attributes: attributes, state: state),
                    timeText: timerText(attributes: attributes, state: state),
                    theme: theme,
                    layout: .lockScreen,
                    showsActions: true
                )
            }
        }
    }
}

@available(iOS 18.0, *)
private struct StandByAwareGlanceCard: View {
    @Environment(\.activityFamily) private var activityFamily

    let attributes: DeeplogSessionAttributes
    let state: DeeplogSessionAttributes.ContentState
    let theme: Theme

    var body: some View {
        SessionGlanceView(
            glance: makeGlance(attributes: attributes, state: state),
            timeText: timerText(attributes: attributes, state: state),
            theme: theme,
            layout: activityFamily == .medium ? .standby : .lockScreen,
            showsActions: true
        )
    }
}
