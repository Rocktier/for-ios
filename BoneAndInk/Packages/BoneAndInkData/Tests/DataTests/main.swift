import Foundation
import BoneAndInkCore
import BoneAndInkData

// BoneAndInkData 数据包完整性测试（80 字合同的 CI 执行者）。

// ---- 1. 真实目录加载 ----

print("Real catalog (glyphs.json via Bundle.module)")
var catalog: [Glyph] = []
var loadError: String?
do {
    catalog = try GlyphCatalog.load()
    check("loads without throwing", true)
} catch {
    loadError = "\(error)"
    check("loads without throwing (\(loadError ?? ""))", false)
}

if !catalog.isEmpty {
    let issues = GlyphCatalog.validate(catalog)
    check("validate() clean (\(issues.joined(separator: "; ")))", issues.isEmpty)

    checkEqual("catalog size 80", catalog.count, 80)
    check("unique ids", Set(catalog.map(\.id)).count == catalog.count)
    check("all traditional non-empty", catalog.allSatisfy { !$0.traditional.isEmpty })
    check("all pinyin non-empty", catalog.allSatisfy { !$0.pinyin.isEmpty })
    check("all insight non-empty", catalog.allSatisfy { !$0.insight.isEmpty })
    check("all poemEcho filled", catalog.allSatisfy { !$0.poemEcho.chinese.isEmpty && !$0.poemEcho.english.isEmpty && !$0.poemEcho.author.isEmpty })
    check("all artwork prompts filled", catalog.allSatisfy { !$0.artwork.generationPrompt.isEmpty })
    check("all formula non-empty", catalog.allSatisfy { !$0.formula.isEmpty })
    check("every glyph has 3 stages in timeline order",
          catalog.allSatisfy { $0.stages.map(\.era) == GlyphEra.timelineOrder })
    check("all svgViewBox non-empty",
          catalog.allSatisfy { g in g.stages.allSatisfy { !$0.svgViewBox.isEmpty } })

    // 主题分布合同：80 = 15+15+15+20+15
    let counts = GlyphAggregation.countsByCategory(in: catalog)
    checkEqual("nature 15", counts[.nature], 15)
    checkEqual("human 15", counts[.human], 15)
    checkEqual("craft 15", counts[.craft], 15)
    checkEqual("philosophy 20", counts[.philosophy], 20)
    checkEqual("seasons 15", counts[.seasons], 15)

    // 免费层合同：恰好 15 个，且跨 5 大主题均衡分布（每主题恰好 3 字）
    let free = catalog.filter(\.free)
    checkEqual("free = 15", free.count, 15)
    for cat in GlyphCategory.allCases {
        checkEqual("free count in \(cat.rawValue) == 3", free.filter { $0.category == cat }.count, 3)
    }

    // 多音字合同：人工校音确认 6 字带 alt（长/朝/好/行/和/乐）；单音字为空数组。
    let multi = catalog.filter { !$0.pinyinAlt.isEmpty }
    checkEqual("exactly 6 multi-reading glyphs", multi.count, 6)
    let multiIds = Set(multi.map(\.id))
    for id in ["chang", "zhao", "hao", "xing-2", "he", "le"] {
        check("multi set contains \(id)", multiIds.contains(id))
    }
    check("no alt repeats the primary reading (和)", !catalog.first { $0.id == "he" }!.pinyinAlt.contains("hé"))

    // 简繁对照：繁体不得等于空且允许与简体同形
    check("trad/simp pairs present", catalog.allSatisfy { !$0.traditional.isEmpty })

    // 意象 + 说文合同：甲骨白话注解 80/80；说文 79/80（朝无原文，禁止编造）。
    check("all oracle intent lines filled", catalog.allSatisfy { !($0.intent ?? "").isEmpty })
    let shuowenFilled = catalog.compactMap { g -> (Glyph, ShuowenEntry)? in g.shuowen.map { (g, $0) } }
    checkEqual("shuowen entries filled 79", shuowenFilled.count, 79)
    check("only 朝 lacks shuowen", Set(catalog.filter { $0.shuowen == nil }.map(\.id)) == ["zhao"])
    check("shuowen text/radical/fanqie non-empty",
          shuowenFilled.allSatisfy { !$0.1.text.isEmpty && !$0.1.radical.isEmpty && !$0.1.fanqie.isEmpty })
    let liushuAllowed: Set<String> = ["象形", "指事", "会意", "形声"]
    check("liushu within 六书四式", shuowenFilled.allSatisfy { liushuAllowed.contains($0.1.liushu) })
    check("liushuGloss English label present", shuowenFilled.allSatisfy { !$0.1.liushuGloss.isEmpty })
    check("shuowen headword is a single 正体", shuowenFilled.allSatisfy { $0.1.headword.count == 1 })
    // 古字体缺字用 oracleChar 修正，展示用繁体不受污染。
    let wang = catalog.first { $0.id == "wang-2" }
    checkEqual("wang-2 oracleChar is 网", wang?.oracleChar, "网")
    check("oracle fontText follows oracleChar", wang?.fontText(for: .oracle) == "网")
    check("wang-2 traditional stays 網", wang?.traditional == "網")
    check("other oracle fontText follows traditional",
          catalog.filter { $0.oracleChar == nil }.allSatisfy { $0.fontText(for: .oracle) == $0.traditional })
    check("seal fontText uses simplified", catalog.allSatisfy { $0.fontText(for: .seal) == $0.hanzi })

    // 三档真源合同：甲骨字头只认《说文》正体；现代态必须落在规范简体字上（楷书库按 GB 取形）。
    check("oracleChar equals 说文 headword", catalog.allSatisfy { $0.oracleChar == nil || $0.oracleChar == $0.shuowen?.headword })
    checkEqual("oracleChar covers every 正体-differing glyph", catalog.compactMap(\.oracleChar).count, 17)
    check("modern fontText uses simplified", catalog.allSatisfy { $0.fontText(for: .modern) == $0.hanzi })
    check("every glyph has three stages", catalog.allSatisfy { g in GlyphEra.allCases.allSatisfy { g.stage(for: $0) != nil } })

    // Daily Glyph 是免费层特性：候选集必须是免费 15 字（函数本身对任意候选集通用）。
    check("daily glyph resolves on real catalog", GlyphAggregation.dailyGlyph(in: catalog, on: Date()) != nil)
    let today = GlyphAggregation.dailyGlyph(in: free, on: Date())
    check("daily glyph resolves on free tier", today != nil)
    check("daily glyph is a free-tier glyph", (today?.free ?? false))

    // PlanLimits（安仍为 Pro 付费字，日为免费字）
    let limits = BnInkPlanLimits()
    let lockedSample = catalog.first { !$0.free }!
    check("pro-unlocked sees paid glyph", limits.isUnlocked(glyph: lockedSample, proUnlocked: true))
    check("non-free glyph locked for free user", !limits.isUnlocked(glyph: lockedSample, proUnlocked: false))
    let freeSample = catalog.first { $0.free }!
    check("free glyph visible without pro", limits.isUnlocked(glyph: freeSample, proUnlocked: false))
    check("status line format", limits.freeStatusLine(in: catalog) == "15 of 80 characters free")
}

// ---- 2. 合成错误用例 ----

print("Synthetic error cases")

func testGlyph(_ id: String) -> Glyph {
    Glyph(
        id: id, hanzi: id, traditional: id, pinyin: "p", pinyinAlt: [],
        meaning: "m", category: .nature, free: true,
        formula: [FormulaPart(hanzi: id, meaning: "s")],
        insight: "i",
        stages: GlyphEra.timelineOrder.map {
            GlyphStage(era: $0, label: "l", note: "n", svgViewBox: "0 0 100 100", svgPath: nil)
        },
        related: [],
        poemEcho: PoemEcho(chinese: "c", english: "e", author: "a"),
        tattooNote: "t",
        artwork: GlyphArtwork(imageName: nil, visualConcept: "v", generationPrompt: "p")
    )
}

// 缺档（少一个 seal）
var broken = (0..<80).map { testGlyph("g\($0)") }
broken[0].stages.removeLast()
let issues = GlyphCatalog.validate(broken)
check("missing stage detected", issues.contains { $0.contains("g0") && $0.contains("stages") })

// 重复 id
var dup = (0..<80).map { testGlyph("g\($0)") }
dup[1].id = "g0"
let dupIssues = GlyphCatalog.validate(dup)
check("duplicate id detected", dupIssues.contains { $0.contains("duplicate") })

// 免费数量漂移
var freeDrift = (0..<80).map { testGlyph("g\($0)") }
freeDrift[5].free = false
let freeIssues = GlyphCatalog.validate(freeDrift)
check("free count drift detected", freeIssues.contains { $0.contains("free count") })

// 主题漂移
var catDrift = (0..<80).map { testGlyph("g\($0)") }
catDrift[9].category = .philosophy
let catIssues = GlyphCatalog.validate(catDrift)
check("category drift detected", catIssues.contains { $0.contains("category") })

// 空 artwork prompt
var noPrompt = (0..<80).map { testGlyph("g\($0)") }
noPrompt[3].artwork.generationPrompt = ""
let promptIssues = GlyphCatalog.validate(noPrompt)
check("empty artwork prompt detected", promptIssues.contains { $0.contains("artwork") })

// 非法 JSON
do {
    _ = try GlyphCatalog.load(from: Data("not json".utf8))
    check("invalid JSON throws", false)
} catch {
    check("invalid JSON throws", true)
}

await reportAndExit("DataTests")
