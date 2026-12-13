import SwiftUI

#if canImport(UIKit)
import UIKit

/// One-time UIKit chrome configuration.
///
/// SwiftUI derives the large-title colour from the trait collection, which is
/// fragile once the app paints its own canvas: a light-mode trait produced a
/// near-black title on our dark background. Pinning the title, bar button and
/// tab bar colours to the same tokens the screens use keeps the chrome and the
/// content in the same palette, in both appearances.
enum AppAppearance {
    static func configure() {
        let titleColor = DesignSystem.uiTextPrimary

        // Scrolled state: opaque enough to keep the inline title readable.
        let scrolled = UINavigationBarAppearance()
        scrolled.configureWithDefaultBackground()
        scrolled.backgroundColor = DesignSystem.uiSurface.withAlphaComponent(0.96)
        scrolled.shadowColor = DesignSystem.uiHairline
        scrolled.titleTextAttributes = [.foregroundColor: titleColor]

        // At rest: transparent so the hero and canvas run edge to edge.
        let edge = UINavigationBarAppearance()
        edge.configureWithTransparentBackground()
        edge.backgroundColor = .clear
        edge.shadowColor = .clear
        edge.titleTextAttributes = [.foregroundColor: titleColor]
        edge.largeTitleTextAttributes = [.foregroundColor: titleColor]

        let bar = UINavigationBar.appearance()
        bar.standardAppearance = scrolled
        bar.compactAppearance = scrolled
        bar.scrollEdgeAppearance = edge
        bar.tintColor = DesignSystem.uiAccent

        let tab = UITabBarAppearance()
        tab.configureWithDefaultBackground()
        tab.backgroundColor = DesignSystem.uiSurface.withAlphaComponent(0.97)
        tab.shadowColor = DesignSystem.uiHairline

        let tabBar = UITabBar.appearance()
        tabBar.standardAppearance = tab
        tabBar.scrollEdgeAppearance = tab
        tabBar.tintColor = DesignSystem.uiAccent
        tabBar.unselectedItemTintColor = DesignSystem.uiTextTertiary
    }
}
#endif
