import AppIntents
import SwiftUI
import WidgetKit

/// 控制中心（iOS 18+）的「开练」按钮。
///
/// 为什么不做成开关：控制中心的状态型控件需要 `ControlValueProvider` 在渲染时
/// 读一次 store 才能显示「正在计时 / 空闲」，而那个 provider 的运行时机由系统决定
/// （包括后台刷新预算）。用一颗按钮表达一个动作更诚实——按下就是开始，不需要
/// 猜控件上的状态是不是最新的。要暂停/结束，桌面组件上有对应按钮。
///
/// 执行环境与桌面组件的按钮完全一致：intent 在扩展进程里跑，写的是 App Group
/// 里那个同一个 store（见 `Sources/DeeplogShared/AppIntents.swift`）。
@available(iOS 18.0, *)
struct DeeplogSessionControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.rocktier.deeplog.control.start") {
            ControlWidgetButton(action: StartPracticeIntent()) {
                Label("Start practice", systemImage: "play.circle")
            }
        }
        .displayName("Start practice")
        .description("Start a practice session from Control Center.")
    }
}
