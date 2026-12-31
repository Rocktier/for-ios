import Foundation
import XCTest
@testable import DeeplogApp

/// Localizable 的机器闸门。
///
/// 存在的理由：SwiftUI 在**缺 key** 时是静默回退英文原文的——漏翻在 CI 里原本是绿的，
/// 只要界面不崩，没人知道少了一句。只有把打进包里的那份资源读出来逐条校验，
/// 才能在 CI 里证明「译文真的进了包、且覆盖了每一条 key」。
///
/// 打包形态说明：构建输入是 `Localizations/<lang>.lproj/Localizable.strings`
/// （由 `scripts/sync_localizations.py` 从 `Resources/Localizable.xcstrings` 摊平）。
/// 直接把 `.xcstrings` 塞进 resources 是不行的——xcodegen 不会为它生成变体组，
/// 也不会把 zh-Hans/zh-Hant 写进 `knownRegions`，包里的 JSON 只是被原样拷进去，
/// 运行时仍然回落英文（CI run 47597488027 实测）。测试仍保留读 `.xcstrings` 的分支，
/// 万一以后换回目录形态也不至于失守。
final class LocalizationCoverageTests: XCTestCase {

    /// 允许「译文 == key」的专有名词；除此之外一律算漏翻。
    private static let sameAsKeyAllowed: Set<String> = ["iCloud Sync", "Deeplog", "Deeplog Pro", "md4ai", "Longown", "Bone & Ink"]

    /// 占位符：%(位置$)?(类型)。类型只认编译器会为 Swift 插值生成的那几种。
    private static let placeholderPattern = #"%(?:(\d+)\$)?(lld|ld|d|@|f|\.\df)"#

    /// Card 1 的两种中文。
    private static let requiredLanguages = ["zh-Hans", "zh-Hant"]

    /// Card 2 的三种新增语言。
    ///
    /// 单独列出来而不是并进 `requiredLanguages`：两条断言要分开红，
    /// 否则「中文漏翻」和「德语漏翻」在 CI 里长成同一个失败，排查得重新数。
    private static let cardTwoLanguages = ["ja", "ko", "de"]

    /// Card A（1.5）的三种新增语言。
    ///
    /// 同样单独成组：西/葡/法里 `min` / `Total` / `OK` 这些词与英文同形，
    /// 最容易被「照抄 key」蒙混过去，独立断言红得更清楚。
    private static let cardALanguages = ["es", "pt-BR", "fr"]

    private static var allLanguages: [String] { requiredLanguages + cardTwoLanguages + cardALanguages }

    // MARK: - 被测资源

    /// key → [语言: 译文]
    private struct Shipped {
        let sourceLanguage: String?
        /// true = 读到的是 .xcstrings 原件；false = 读到的是编译后的 .strings 表
        let isCatalogJSON: Bool
        let translations: [String: [String: String]]
        /// .xcstrings 才有的 state（编译后的 .strings 没有这个字段）
        let states: [String: [String: String]]
    }

    private func appBundle() throws -> Bundle {
        // AppModel 编在 App target 里，Bundle(for:) 拿到的就是 DeeplogApp.app
        Bundle(for: AppModel.self)
    }

    private func loadShipped() throws -> Shipped {
        let bundle = try appBundle()

        if let url = bundle.url(forResource: "Localizable", withExtension: "xcstrings") {
            return try loadCatalogJSON(at: url)
        }

        var translations: [String: [String: String]] = [:]
        var sawAnyTable = false
        for language in ["en"] + Self.allLanguages {
            guard let path = bundle.path(
                forResource: "Localizable",
                ofType: "strings",
                inDirectory: nil,
                forLocalization: language
            ) else { continue }
            sawAnyTable = true
            let table = (NSDictionary(contentsOfFile: path) as? [String: String]) ?? [:]
            for (key, value) in table {
                translations[key, default: [:]][language] = value
            }
        }

        guard sawAnyTable else {
            XCTFail(
                """
                包里既没有 Localizable.xcstrings，也没有任何 <lang>.lproj/Localizable.strings。
                bundle=\(bundle.bundlePath)
                可用本地化=\(bundle.localizations.sorted())
                相关资源=\(bundle.paths(forResourcesOfType: nil, inDirectory: nil).filter { $0.contains("lproj") || $0.contains("Localizable") })
                多半是 project.yml 里没给 target 声明 Resources/Localizable.xcstrings 资源条目。
                """
            )
            throw XCTSkip("没有本地化资源，后续断言无意义")
        }

        // 编译产物看不出基准语言：用 en 表是否出现间接判断（en 表缺失时不做基准语言断言）
        let sourceLanguage = translations.values.contains { $0["en"] != nil } ? "en" : nil
        return Shipped(
            sourceLanguage: sourceLanguage,
            isCatalogJSON: false,
            translations: translations,
            states: [:]
        )
    }

    private func loadCatalogJSON(at url: URL) throws -> Shipped {
        struct Catalog: Decodable {
            struct Unit: Decodable {
                let state: String?
                let value: String?
            }
            struct Localization: Decodable {
                let stringUnit: Unit?
            }
            struct Entry: Decodable {
                let localizations: [String: Localization]?
            }
            let sourceLanguage: String
            let strings: [String: Entry]
            let version: String
        }

        let data = try Data(contentsOf: url)
        let catalog = try JSONDecoder().decode(Catalog.self, from: data)
        var translations: [String: [String: String]] = [:]
        var states: [String: [String: String]] = [:]
        for (key, entry) in catalog.strings {
            for (language, localization) in entry.localizations ?? [:] {
                guard let unit = localization.stringUnit else { continue }
                translations[key, default: [:]][language] = unit.value ?? ""
                if let state = unit.state {
                    states[key, default: [:]][language] = state
                }
            }
        }
        return Shipped(
            sourceLanguage: catalog.sourceLanguage,
            isCatalogJSON: true,
            translations: translations,
            states: states
        )
    }

    // MARK: - 断言

    func testEveryKeyHasSimplifiedAndTraditionalChinese() throws {
        try assertCoverage(for: Self.requiredLanguages)
    }

    /// Card 2 的闸门：日 / 韩 / 德。
    ///
    /// 与中文那条共用同一套判据，只是换了语言表。德语是这组里最容易漏的——
    /// `Name` / `Timer` / `Start` / `Version` 这些词德语拼写与英文完全相同，
    /// 手滑直接照抄 key 的话界面「看起来是德语」，闸门必须判它是漏翻。
    func testJapaneseKoreanGermanAreComplete() throws {
        try assertCoverage(for: Self.cardTwoLanguages)
    }

    /// Card A 的闸门：西语 / 巴西葡语 / 法语。
    ///
    /// 判据与中文、德文共用同一套；额外盯同形词——`min`、`Total`、`OK`、
    /// `Pause`、`Version` 在罗曼语族里拼写与英文一样，照抄 key 会「看起来翻好了」，
    /// 只有 `value == key` 这条断言能拦住。
    func testSpanishPortugueseFrenchAreComplete() throws {
        try assertCoverage(for: Self.cardALanguages)
    }

    private func assertCoverage(for languages: [String]) throws {
        let shipped = try loadShipped()

        if let sourceLanguage = shipped.sourceLanguage {
            XCTAssertEqual(sourceLanguage, "en", "基准语言必须是 en（英文原文一字不改）")
        }
        XCTAssertGreaterThan(
            shipped.translations.count, 250,
            "目录里只有 \(shipped.translations.count) 条，像是没做完"
        )

        var failures: [String] = []
        for (key, byLanguage) in shipped.translations.sorted(by: { $0.key < $1.key }) {
            let keySpecs = Self.placeholders(in: key)
            if keySpecs.mixedPositional {
                failures.append("[\(key)] 英文 key 里位置参数与隐式参数混用，格式化会错位")
            }
            for language in languages {
                guard let value = byLanguage[language] else {
                    failures.append("[\(key)] 缺 \(language)")
                    continue
                }
                if shipped.isCatalogJSON {
                    XCTAssertEqual(
                        shipped.states[key]?[language], "translated",
                        "[\(key)] \(language) state 不是 translated"
                    )
                }
                if value.isEmpty {
                    failures.append("[\(key)] \(language) 译文为空")
                    continue
                }
                if value == key, !Self.sameAsKeyAllowed.contains(key) {
                    failures.append("[\(key)] \(language) 译文与 key 相同（漏翻）")
                }
                let valueSpecs = Self.placeholders(in: value)
                if valueSpecs.mixedPositional {
                    failures.append("[\(key)] \(language) 译文里位置参数与隐式参数混用")
                }
                if valueSpecs.byKind != keySpecs.byKind {
                    failures.append(
                        "[\(key)] \(language) 占位符不一致：key=\(keySpecs.byKind) 译文=\(valueSpecs.byKind)"
                    )
                }
                if value.filter({ $0 == "\n" }).count != key.filter({ $0 == "\n" }).count {
                    failures.append("[\(key)] \(language) 译文换行数与 key 不一致（多行文案会被压成一行）")
                }
            }
        }

        XCTAssertTrue(failures.isEmpty, "本地化自检失败（\(languages)）：\n" + failures.joined(separator: "\n"))
    }

    /// 证明译文在运行时真的取得到（不是文件躺在 bundle 里却查不到）。
    ///
    /// 两条路都验，因为它们回答的是两个不同的问题：
    /// 1. `bundle.localizations` 里有没有 zh-Hans —— 这决定 iOS 会不会**主动**把 App
    ///    切到中文（缺了就是「文件在、系统不用」，用户升级后界面仍是英文）；
    /// 2. 直接开 `<lang>.lproj` 子 bundle 查 key —— 这证明表本身的内容和 key 对得上。
    func testChineseIsResolvableAtRuntime() throws {
        let bundle = try appBundle()
        let localizations = bundle.localizations
        for language in Self.requiredLanguages {
            XCTAssertTrue(
                localizations.contains(language),
                """
                bundle.localizations 不含 \(language)：\n实际=\(localizations.sorted())
                说明 Info.plist 少声明了 CFBundleLocalizations，系统不会把 App 当成中文可用。
                """
            )
        }

        for (language, expected) in [("zh-Hans", "开始"), ("zh-Hant", "開始"), ("en", "Start")] {
            let url = try XCTUnwrap(
                bundle.url(forResource: language, withExtension: "lproj"),
                "包里没有 \(language).lproj"
            )
            let table = try XCTUnwrap(Bundle(url: url), "\(language).lproj 打不开")
            let value = table.localizedString(forKey: "Start", value: nil, table: nil)
            XCTAssertEqual(value, expected, "\(language) 里 \"Start\" 查出来是 \(value)")
        }
    }

    /// 九种语言都要被系统认得，且每张表都真的能查出词条。
    ///
    /// 这条比中文那条更贪心：逐个语言开 `<lang>.lproj` 子 bundle 查同一个 key，
    /// 九条都应命中各自的译文。任何一条回落到 "Start"，就说明那门语言的表
    /// 要么没进包、要么 Info.plist 没声明 `CFBundleLocalizations`（iOS 只认声明过的）。
    func testAllNineLanguagesResolveAtRuntime() throws {
        let bundle = try appBundle()
        let localizations = bundle.localizations
        for language in Self.allLanguages {
            XCTAssertTrue(
                localizations.contains(language),
                """
                bundle.localizations 不含 \(language)：\n实际=\(localizations.sorted())
                说明 project.yml 的 CFBundleLocalizations 少声明了一门语言，
                文件在包里也不会被系统选中。
                """
            )
        }

        let expected: [String: String] = [
            "en": "Start",
            "zh-Hans": "开始",
            "zh-Hant": "開始",
            "ja": "開始",
            "ko": "시작",
            "de": "Starten",
            "es": "Iniciar",
            "pt-BR": "Iniciar",
            "fr": "Démarrer",
        ]
        for (language, value) in expected {
            let url = try XCTUnwrap(bundle.url(forResource: language, withExtension: "lproj"), "包里没有 \(language).lproj")
            let table = try XCTUnwrap(Bundle(url: url), "\(language).lproj 打不开")
            XCTAssertEqual(
                table.localizedString(forKey: "Start", value: nil, table: nil),
                value,
                "\(language) 里 \"Start\" 查出来不对"
            )
        }
    }

    /// App bundle 里真的要有 zh-Hans / zh-Hant 的 `.lproj` 表。
    /// 这条专治「目录躺在仓库里但没进包」：失败时先怀疑 `project.yml` 的 `Localizations`
    /// 条目，再怀疑 `scripts/sync_localizations.py` 没跑。
    func testAppBundleShipsChineseTables() throws {
        let bundle = try appBundle()
        for language in Self.requiredLanguages {
            let path = bundle.path(
                forResource: "Localizable",
                ofType: "strings",
                inDirectory: nil,
                forLocalization: language
            )
            XCTAssertNotNil(
                path,
                """
                App bundle 里没有 \(language).lproj/Localizable.strings。
                bundle=\(bundle.bundlePath)
                可用本地化=\(bundle.localizations.sorted())
                排查顺序：① project.yml 的 DeeplogApp target 是否含 `- path: Localizations`；
                ② `python3 scripts/sync_localizations.py` 是否跑过并提交。
                """
            )
        }
    }

    /// Widget 扩展读的是**自己 bundle** 里的那份表：漏了 project.yml 里扩展的资源条目，
    /// 主 App 全中文、桌面组件仍是英文。扩展没嵌进测试宿主时跳过（不让它假红）。
    func testWidgetExtensionShipsItsOwnCatalog() throws {
        let bundle = try appBundle()
        guard let plugins = bundle.builtInPlugInsURL,
              let widget = Bundle(url: plugins.appendingPathComponent("DeeplogWidget.appex")) else {
            throw XCTSkip("测试宿主里没有嵌入 DeeplogWidget.appex（跳过，不判失败）")
        }
        for language in Self.allLanguages {
            XCTAssertNotNil(
                widget.path(
                    forResource: "Localizable",
                    ofType: "strings",
                    inDirectory: nil,
                    forLocalization: language
                ),
                """
                DeeplogWidget.appex 里没有 \(language) 的 Localizable.strings：
                project.yml 的 DeeplogWidget target 少了 `- path: Localizations`。
                """
            )
        }
    }

    // MARK: - 占位符解析

    private struct Placeholders {
        var byKind: [String: Int] = [:]
        var mixedPositional = false
    }

    private static func placeholders(in text: String) -> Placeholders {
        var result = Placeholders()
        let regex = try! NSRegularExpression(pattern: placeholderPattern)
        let range = NSRange(text.startIndex..., in: text)
        var sawPositional = false
        var sawImplicit = false
        for match in regex.matches(in: text, range: range) {
            if match.range(at: 1).location == NSNotFound { sawImplicit = true } else { sawPositional = true }
            let kind = Range(match.range(at: 2), in: text).map { String(text[$0]) } ?? ""
            result.byKind[kind, default: 0] += 1
        }
        result.mixedPositional = sawPositional && sawImplicit
        return result
    }
}
