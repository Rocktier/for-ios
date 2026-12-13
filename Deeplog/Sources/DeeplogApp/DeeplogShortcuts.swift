import AppIntents

/// Siri / 快捷指令短语只在 **App target** 注册。
///
/// 三个 intent 本体住在 `Sources/DeeplogShared/AppIntents.swift`——桌面组件与
/// 控制中心也要执行它们（原地 Start / Pause），所以必须两边都编译。
/// 但 `AppShortcutsProvider` 的角色是「向系统登记这个 App 有哪些语音短语」，
/// 那是 App 的事：放进扩展会让同一个 App 出现两份短语注册。
struct DeeplogShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartPracticeIntent(),
            phrases: [
                "Start practice in \(.applicationName)",
                "Begin a session in \(.applicationName)"
            ],
            shortTitle: "Start practice",
            systemImageName: "play.circle"
        )
        AppShortcut(
            intent: PauseSessionIntent(),
            phrases: [
                "Pause practice in \(.applicationName)",
                "Pause session in \(.applicationName)"
            ],
            shortTitle: "Pause practice",
            systemImageName: "pause.circle"
        )
        AppShortcut(
            intent: FinishSessionIntent(),
            phrases: [
                "Finish session in \(.applicationName)",
                "End practice in \(.applicationName)"
            ],
            shortTitle: "Finish session",
            systemImageName: "stop.circle"
        )
        AppShortcut(
            intent: PracticeTodayIntent(),
            phrases: [
                "My practice today in \(.applicationName)",
                "How much have I practiced in \(.applicationName)"
            ],
            shortTitle: "Practice today",
            systemImageName: "clock.badge.checkmark"
        )
    }
}
