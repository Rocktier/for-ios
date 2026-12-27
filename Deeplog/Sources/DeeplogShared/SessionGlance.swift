import AppIntents
import SwiftUI
import DeeplogUI

/// 「这次会话」在锁屏 / StandBy 上要显示的事实。
///
/// 为什么单独抽出来：`ActivityViewContext` 只有在扩展进程里由 ActivityKit 造得出来，
/// 单元测试拿不到。把要显示的事抽成纯值，App target 也能构造一份来 `ImageRenderer` 渲图，
/// 于是「StandBy 横屏下数字是否居中、有没有被裁」在没有真机时也有证据。
struct SessionGlance {
    var projectTitle: String
    var focus: String?
    var isFinished = false
    var isDeepMode = false
    var isInterrupted = false
    var isPaused = false
    var plannedMinutes: Int?

    var iconName: String {
        if isFinished { return "checkmark.circle.fill" }
        return isDeepMode ? "dial.medium" : "circle.inset.filled"
    }

    /// 状态行。返回 String（`Text(String)` 不查表），所以这里逐句显式取译文。
    var subtitle: String {
        if isFinished { return String(localized: "Saved to your record") }
        if isDeepMode {
            if isInterrupted { return String(localized: "Interrupted · you left the app") }
            return String(localized: "Deep Mode · \(plannedMinutes ?? 0) min")
        }
        return isPaused ? String(localized: "Paused") : String(localized: "Running")
    }
}

/// 同一份数据的两种排布。
enum GlanceLayout {
    /// 锁屏卡片：图标 + 文字 + 时间挤在一行（空间只有一条）
    case lockScreen
    /// StandBy 横屏：机器横放在床头，数字是唯一的主角
    case standby

    var timerFont: Font {
        switch self {
        case .lockScreen:
            return .title3.monospacedDigit()
        case .standby:
            // 64pt 是「三步之外能读」的下限；球形数字让秒位不跳动
            return .system(size: 64, weight: .light, design: .rounded).monospacedDigit()
        }
    }
}

/// 锁屏 / StandBy 的会话卡片。
///
/// 时间那一段由调用方传 `Text` 进来：生产路径给 `Text(timerInterval:)`（系统逐秒自走），
/// 渲染测试给静态文本。**布局才是这里要验的东西**，计时的走秒逻辑不在这里重复。
struct SessionGlanceView: View {
    let glance: SessionGlance
    let timeText: Text
    let theme: Theme
    var layout: GlanceLayout = .lockScreen
    /// 锁屏 Live Activity 才显示「暂停 / 结束」原地按钮（桌面测试渲染默认关）。
    var showsActions = false

    var body: some View {
        switch layout {
        case .lockScreen:
            lockScreenBody
        case .standby:
            standbyBody
        }
    }

    private var lockScreenBody: some View {
        VStack(spacing: 10) {
            HStack(spacing: 14) {
                Image(systemName: glance.iconName)
                    .font(.title)
                    .foregroundStyle(theme.accent)

                VStack(alignment: .leading, spacing: 3) {
                    Text(glance.projectTitle)
                        .font(.headline)
                        .lineLimit(1)
                    if let focus = glance.focus, !focus.isEmpty, !glance.isFinished {
                        Text(focus)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Text(glance.subtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)

                timeText
                    .font(layout.timerFont)
                    .multilineTextAlignment(.trailing)
            }

            // 锁屏原地控制：暂停 / 恢复 / 结束并保存。结束态保留回顾卡，不再显示动作。
            if showsActions, !glance.isFinished {
                HStack(spacing: 8) {
                    if glance.isPaused {
                        Button(intent: ResumeLiveActivityIntent()) {
                            Label("Resume", systemImage: "play.fill")
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, minHeight: 32)
                        }
                        .buttonStyle(.plain)
                        .background(Capsule().fill(Color.white.opacity(0.16)))
                        .foregroundStyle(.white)
                    } else if !glance.isDeepMode {
                        Button(intent: PauseLiveActivityIntent()) {
                            Label("Pause", systemImage: "pause.fill")
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, minHeight: 32)
                        }
                        .buttonStyle(.plain)
                        .background(Capsule().fill(Color.white.opacity(0.16)))
                        .foregroundStyle(.white)
                    }
                    Button(intent: FinishLiveActivityIntent()) {
                        Label("End session", systemImage: "stop.fill")
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, minHeight: 32)
                    }
                    .buttonStyle(.plain)
                    .background(Capsule().fill(theme.accent.opacity(0.28)))
                    .foregroundStyle(.white)
                }
            }
        }
        .padding(16)
    }

    private var standbyBody: some View {
        // StandBy 挂在那里好几个小时，信息密度要低：标题一行、数字一个大、状态一行。
        VStack(spacing: 8) {
            HStack(spacing: 7) {
                Image(systemName: glance.iconName)
                    .font(.subheadline)
                    .foregroundStyle(theme.accent)
                Text(glance.projectTitle)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.75))
                    .lineLimit(1)
            }

            timeText
                .font(layout.timerFont)
                .foregroundStyle(.white)

            Text(glance.subtitle)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.6))
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
}
