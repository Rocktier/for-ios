import SwiftUI
import DeeplogUI

/// 扩展进程里的主题解析。
/// Widget 跑在独立进程，读不到 App 的 standard defaults；
/// ThemeController 会把当前主题镜像到 App Group，这里按同一套规则还原，
/// 让桌面组件与 App 同色，而不是套一层无关的系统强调色。
enum WidgetTheme {
    static func resolved(for scheme: ColorScheme) -> Theme {
        let defaults = UserDefaults(suiteName: "group.com.rocktier.deeplog")
        let followSystem = defaults?.bool(forKey: "widgetFollowSystem") ?? false
        if followSystem {
            let light = defaults?.string(forKey: "widgetThemeLight") ?? "green"
            let dark = defaults?.string(forKey: "widgetThemeDark") ?? "midnight"
            return Theme.resolved(scheme == .dark ? dark : light)
        }
        let selected = defaults?.string(forKey: "widgetThemeSelected") ?? "midnight"
        return Theme.resolved(selected)
    }
}
