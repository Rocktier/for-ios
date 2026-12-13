import SwiftUI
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
        }
    }

    init() {
        themeID = UserDefaults.standard.string(forKey: themeKey) ?? "midnight"
    }

    func resolve(for scheme: ColorScheme) -> Theme {
        _ = scheme
        return Theme.resolved(themeID)
    }
}
