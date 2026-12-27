import XCTest
import SwiftUI
import UIKit
import BoneAndInkCore
import BoneAndInkData
import BoneAndInkUI
@testable import BoneAndInkApp

@MainActor
final class BoneAndInkTests: XCTestCase {
    private var catalog: [Glyph] = []

    override func setUpWithError() throws {
        catalog = try GlyphCatalog.load()
    }

    // MARK: - 目录与限制

    func testCatalogMatchesPlanLimits() {
        let limits = BnInkPlanLimits()
        XCTAssertEqual(catalog.count, limits.totalCatalogCount)
        XCTAssertEqual(catalog.filter(\.free).count, limits.freeGlyphCount)
    }

    // MARK: - 内购

    func testStoreManagerStartsWithLockedState() {
        XCTAssertEqual(StoreManager.productID, "com.rocktier.boneandink.pro")
        let store = StoreManager()
        XCTAssertFalse(store.isUnlocked)
        XCTAssertNil(store.product)
        XCTAssertNil(store.lastError)
    }

    // MARK: - 深链

    func testDeepLinkOpensFreeGlyph() throws {
        let free = try XCTUnwrap(catalog.first(where: { $0.id == "ri" }))
        let url = try XCTUnwrap(URL(string: "boneandink://glyph/ri"))
        XCTAssertEqual(GlyphDeepLink.resolve(url, in: catalog, proUnlocked: false), .open(free))
    }

    func testDeepLinkGatesLockedGlyph() throws {
        let locked = try XCTUnwrap(catalog.first(where: { $0.id == "an" }))
        XCTAssertFalse(locked.free)
        let url = try XCTUnwrap(URL(string: "boneandink://glyph/an"))
        XCTAssertEqual(GlyphDeepLink.resolve(url, in: catalog, proUnlocked: false), .paywall)
        XCTAssertEqual(GlyphDeepLink.resolve(url, in: catalog, proUnlocked: true), .open(locked))
    }

    func testDeepLinkRejectsUnknownAndMalformed() throws {
        let unknown = try XCTUnwrap(URL(string: "boneandink://glyph/not-a-glyph"))
        let wrongHost = try XCTUnwrap(URL(string: "boneandink://other/ri"))
        let wrongScheme = try XCTUnwrap(URL(string: "https://glyph/ri"))
        XCTAssertNil(GlyphDeepLink.resolve(unknown, in: catalog, proUnlocked: true))
        XCTAssertNil(GlyphDeepLink.resolve(wrongHost, in: catalog, proUnlocked: true))
        XCTAssertNil(GlyphDeepLink.resolve(wrongScheme, in: catalog, proUnlocked: true))
    }

    // MARK: - 三题测试

    func testQuizShapeAndPinyinFolding() {
        XCTAssertEqual(FindYourGlyphView.questions.count, 3)
        for question in FindYourGlyphView.questions {
            XCTAssertEqual(question.options.count, 4, "\(question.id) should offer 4 options")
            XCTAssertEqual(Set(question.options.map(\.id)).count, 4, "\(question.id) option ids must be unique")
        }
        XCTAssertEqual(FindYourGlyphView.foldedPinyin("Míng"), "ming")
        XCTAssertEqual(FindYourGlyphView.foldedPinyin("ān"), "an")
    }

    func testQuizScoreCountsKeywordPinyinAndCategory() throws {
        let an = try XCTUnwrap(catalog.first(where: { $0.id == "an" }))
        let calm = try XCTUnwrap(FindYourGlyphView.questions.first?.options.first(where: { $0.id == "calm" }))
        // 安: meaning "Peace · Safe" 命中 peace+safe（+6），拼音 an（+3），类别 philosophy（+2）
        XCTAssertEqual(FindYourGlyphView.score(an, answers: [calm]), 11)
    }

    func testQuizBestGlyphIsDeterministic() throws {
        let answers = FindYourGlyphView.questions.compactMap { $0.options.first }
        let forward = FindYourGlyphView.bestGlyph(in: catalog, answers: answers)
        let reversed = FindYourGlyphView.bestGlyph(in: Array(catalog.reversed()), answers: answers)
        let best = try XCTUnwrap(forward)
        XCTAssertEqual(best, reversed)
        XCTAssertGreaterThan(FindYourGlyphView.score(best, answers: answers), 0)

        // 64 组合分布防坍缩回归：免费 15 字池覆 ≥10 字，Pro 80 字池覆 ≥30 字。
        let freePool = catalog.filter(\.free)
        var freeHits = Set<String>()
        var proHits = Set<String>()
        for o0 in FindYourGlyphView.questions[0].options {
            for o1 in FindYourGlyphView.questions[1].options {
                for o2 in FindYourGlyphView.questions[2].options {
                    if let f = FindYourGlyphView.bestGlyph(in: freePool, answers: [o0, o1, o2]) {
                        freeHits.insert(f.id)
                    }
                    if let p = FindYourGlyphView.bestGlyph(in: catalog, answers: [o0, o1, o2]) {
                        proHits.insert(p.id)
                    }
                }
            }
        }
        XCTAssertGreaterThanOrEqual(freeHits.count, 10, "free quiz pool collapsed to \(freeHits.count) distinct glyphs")
        XCTAssertGreaterThanOrEqual(proHits.count, 30, "pro quiz pool collapsed to \(proHits.count) distinct glyphs")
    }

    // MARK: - 索评计数

    func testReviewGateCountsDeduplicatedViewsAndShare() throws {
        try XCTSkipIf(ProcessInfo.processInfo.arguments.contains("-uiTest"))
        let defaults = UserDefaults.standard
        defer {
            defaults.removeObject(forKey: ReviewGate.viewedKey)
            defaults.removeObject(forKey: ReviewGate.shareKey)
            defaults.removeObject(forKey: ReviewGate.requestedKey)
        }
        defaults.removeObject(forKey: ReviewGate.viewedKey)
        defaults.removeObject(forKey: ReviewGate.shareKey)
        defaults.removeObject(forKey: ReviewGate.requestedKey)

        ReviewGate.recordGlyphViewed("ri")
        ReviewGate.recordGlyphViewed("ri")
        ReviewGate.recordShare()
        let viewed = Set(defaults.stringArray(forKey: ReviewGate.viewedKey) ?? [])
        XCTAssertEqual(viewed, ["ri"])
        XCTAssertEqual(defaults.integer(forKey: ReviewGate.shareKey), 1)
        // 仅 1 个不同字：还没到 5 字门槛
        XCTAssertFalse(defaults.bool(forKey: ReviewGate.requestedKey))

        for id in ["shan", "shui", "mu"] {
            ReviewGate.recordGlyphViewed(id)
        }
        XCTAssertFalse(defaults.bool(forKey: ReviewGate.requestedKey), "4 viewed glyphs must not trigger review")
    }

    // MARK: - 深色导出的前景色回归

    func testDarkThemeCanvasDrawsLightForeground() throws {
        let stage = try XCTUnwrap(catalog.first(where: { $0.id == "ri" })?.stage(for: .oracle))
        let theme = BnInkTheme.midnightInk
        let view = GlyphPathCanvas(stage: stage, fallback: "日", lineWidth: 3, foreground: theme.ink)
            .frame(width: 64, height: 64)
            .background(theme.background)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 1
        let image = try XCTUnwrap(renderer.uiImage?.cgImage)

        let width = image.width
        let height = image.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let context = try XCTUnwrap(CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        var brightest = 0.0
        for i in stride(from: 0, to: pixels.count, by: 4) {
            let luma = (0.2126 * Double(pixels[i]) + 0.7152 * Double(pixels[i + 1]) + 0.0722 * Double(pixels[i + 2])) / 255.0
            brightest = max(brightest, luma)
        }
        // 松烟夜底色 luma ≈ 0.07；月白墨色若画出，必有亮像素
        XCTAssertGreaterThan(brightest, 0.6, "dark export must not draw black ink on black")
    }
}
