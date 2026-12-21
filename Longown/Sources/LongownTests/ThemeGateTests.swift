import XCTest
import LongownUI

final class ThemeGateTests: XCTestCase {
    func testProThemesDemotedForFreeUsers() {
        for theme in Theme.all where theme.isPro {
            XCTAssertEqual(Theme.clamp(theme.id, pro: false), Theme.midnight.id)
        }
    }

    func testFreeThemesSurviveClamp() {
        for theme in Theme.all where !theme.isPro {
            XCTAssertEqual(Theme.clamp(theme.id, pro: false), theme.id)
        }
    }

    func testProUsersKeepProTheme() {
        XCTAssertEqual(Theme.clamp(Theme.deepPurple.id, pro: true), Theme.deepPurple.id)
    }

    func testUnknownThemeFallsBackToMidnight() {
        XCTAssertEqual(Theme.resolved("does-not-exist").id, Theme.midnight.id)
    }
}
