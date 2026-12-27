import SwiftUI
import WidgetKit
import LongownData
import LongownUI

@MainActor
@Observable
final class ThemeController {
    private let themeKey = "longown.theme.id"

    var themeID: String {
        didSet {
            UserDefaults.standard.set(themeID, forKey: themeKey)
            UserDefaults(suiteName: LongownAppGroup.id)?.set(themeID, forKey: themeKey)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    init() {
        themeID = UserDefaults.standard.string(forKey: themeKey) ?? "midnight"
    }

    func resolve(for scheme: ColorScheme) -> Theme {
        _ = scheme
        return Theme.resolved(themeID)
    }

    /// 权益确认后收敛主题：只在**已经知道**用户不是 Pro 时才降级。
    /// `.unknown` 阶段绝不动手动 `themeID`——冷启动时权益还没刷回来，
    /// 那时降级会把合法 Pro 用户的选择抹掉，而且抹完不会再自动恢复。
    func syncEntitlement(with state: StoreManager.Entitlement) {
        guard state != .unknown else { return }
        let pro = state == .purchased
        let group = UserDefaults(suiteName: LongownAppGroup.id)
        if group?.object(forKey: "longown.pro") as? Bool != pro {
            group?.set(pro, forKey: "longown.pro")
            WidgetCenter.shared.reloadAllTimelines()
        }
        let clamped = Theme.clamp(themeID, pro: pro)
        if clamped != themeID { themeID = clamped }
    }
}
