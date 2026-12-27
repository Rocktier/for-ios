import Foundation
import BoneAndInkCore

// BoneAndInkCore 纯逻辑测试（零依赖 runner）。
// 注意：`nonisolated(unsafe)` 全局计数 + @MainActor 报告，Swift 6 严格并发下可用。

// ---- 测试数据 ----

func glyph(_ id: String, category: GlyphCategory, free: Bool = false) -> Glyph {
    Glyph(
        id: id, hanzi: id, traditional: id, pinyin: "test", pinyinAlt: [],
        meaning: "Test", category: category, free: free,
        formula: [FormulaPart(hanzi: id, meaning: "self")],
        insight: "insight",
        stages: GlyphEra.timelineOrder.map {
            GlyphStage(era: $0, label: $0.displayLabel, note: "note", svgViewBox: "0 0 100 100", svgPath: nil)
        },
        related: [],
        poemEcho: PoemEcho(chinese: "ch", english: "en", author: "au"),
        tattooNote: "safe",
        artwork: GlyphArtwork(imageName: nil, visualConcept: "v", generationPrompt: "p")
    )
}

var sample: [Glyph] = []
for i in 0..<15 { sample.append(glyph("n\(i)", category: .nature, free: true)) }
for i in 0..<10 { sample.append(glyph("p\(i)", category: .philosophy)) }
sample.append(glyph("ming", category: .philosophy))

// ---- 1. Era 排序 ----

print("GlyphEra")
check("timeline order is oracle < seal < modern",
      GlyphEra.timelineOrder == [.oracle, .seal, .modern])
check("Comparable: oracle < seal", GlyphEra.oracle < GlyphEra.seal)
check("display labels non-empty", GlyphEra.allCases.allSatisfy { !$0.displayLabel.isEmpty })

// ---- 2. Daily Glyph 确定性 ----

print("Daily Glyph")
let day = Date(timeIntervalSince1970: 0)
let a = GlyphAggregation.dailyGlyph(in: sample, on: day)
let b = GlyphAggregation.dailyGlyph(in: sample, on: day)
check("same day returns same glyph", a?.id == b?.id)
check("order-independent", GlyphAggregation.dailyGlyph(in: sample.reversed(), on: day)?.id == a?.id)
let later = Date(timeIntervalSince1970: 86_400 * 3)
check("different day may differ (deterministic per day)",
      GlyphAggregation.dailyGlyph(in: sample, on: later) != nil)
check("empty catalog returns nil", GlyphAggregation.dailyGlyph(in: [], on: day) == nil)

// ---- 2b. 本地历法日序（跨夏令时连续日不重复/不跳号）----

print("Calendar day index")
var laCalendar = Calendar(identifier: .gregorian)
laCalendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
var laComponents = DateComponents()
laComponents.year = 2026
laComponents.month = 3
laComponents.day = 7
laComponents.hour = 12
let beforeDST = laCalendar.date(from: laComponents)!
laComponents.day = 8
let afterDST = laCalendar.date(from: laComponents)!
checkEqual("consecutive local days differ by 1 across DST",
           GlyphAggregation.calendarDayIndex(for: afterDST, calendar: laCalendar)
           - GlyphAggregation.calendarDayIndex(for: beforeDST, calendar: laCalendar), 1)
check("same local day before/after noon shares index",
      GlyphAggregation.calendarDayIndex(for: beforeDST, calendar: laCalendar)
      == GlyphAggregation.calendarDayIndex(for: beforeDST.addingTimeInterval(-6 * 3600), calendar: laCalendar))

// ---- 3. 类目计数 ----

print("Category counts")
checkEqual("nature count", GlyphAggregation.count(in: sample, category: .nature), 15)
checkEqual("philosophy count", GlyphAggregation.count(in: sample, category: .philosophy), 11)
checkEqual("seasons count", GlyphAggregation.count(in: sample, category: .seasons), 0)
let counts = GlyphAggregation.countsByCategory(in: sample)
checkEqual("countsByCategory nature", counts[.nature], 15)

// ---- 4. 免费层与进度 ----

print("Free tier")
checkEqual("free count", GlyphAggregation.freeCount(in: sample), 15)
checkEqual("progress when all unlocked", GlyphAggregation.progress(unlockedCount: sample.count, in: sample), 1.0)
check("progress clamps at 1.0", GlyphAggregation.progress(unlockedCount: 999, in: sample) == 1.0)
checkEqual("progress at 15/26", GlyphAggregation.progress(unlockedCount: 15, in: sample), 15.0 / 26.0)

// ---- 5. Glyph 查询 ----

print("Glyph queries")
let g = glyph("zi", category: .nature)
check("stage(for:) returns era", g.stage(for: .oracle)?.era == .oracle)
check("stage(for:) nil-safe", g.stage(for: .modern) != nil)
check("hasAncientArtwork false when all paths nil", g.hasAncientArtwork == false)
var withPath = g
withPath.stages[0].svgPath = "M0,0 L10,10"
check("hasAncientArtwork true with oracle path", withPath.hasAncientArtwork)

// ---- 6. SVG path 解析 ----

print("Glyph path parsing")
let cmds = GlyphPathParser.parse("M0,0 L10,10 Q5,5 1,2")
checkEqual("command count", cmds.count, 3)
check("letters preserved", cmds.map(\.letter) == ["M", "L", "Q"])
checkEqual("params of last command", cmds[2].values, [5, 5, 1, 2])
check("empty source yields nothing", GlyphPathParser.parse("").isEmpty)
let sep = GlyphPathParser.parse("M10 20L-3.5,4")
checkEqual("space-separated commands", sep.count, 2)
checkEqual("negative value kept", sep[1].values, [-3.5, 4])

// ---- 7. 造字砚台 RadicalAlchemyEngine ----

print("RadicalAlchemyEngine")
var xiu = glyph("xiu", category: .human, free: true)
xiu.hanzi = "休"
xiu.formula = [FormulaPart(hanzi: "人", meaning: "person"), FormulaPart(hanzi: "木", meaning: "tree")]
var lin = glyph("lin", category: .nature, free: false)
lin.hanzi = "林"
lin.formula = [FormulaPart(hanzi: "木", meaning: "tree"), FormulaPart(hanzi: "木", meaning: "tree")]
var sen = glyph("sen", category: .nature, free: false)
sen.hanzi = "森"
sen.formula = [
    FormulaPart(hanzi: "木", meaning: "tree"),
    FormulaPart(hanzi: "木", meaning: "tree"),
    FormulaPart(hanzi: "木", meaning: "tree"),
]
let alchemyCatalog = [xiu, lin, sen, glyph("ri", category: .nature, free: true)]
checkEqual("craftable count excludes 1-part glyphs", RadicalAlchemyEngine.craftableGlyphs(in: alchemyCatalog).count, 3)
checkEqual("order-independent 2-part match (木+人 -> 休)", RadicalAlchemyEngine.match(components: ["木", "人"], in: alchemyCatalog)?.id, "xiu")
checkEqual("2-duplicate match (木+木 -> 林)", RadicalAlchemyEngine.match(components: ["木", "木"], in: alchemyCatalog)?.id, "lin")
checkEqual("3-duplicate match (木+木+木 -> 森)", RadicalAlchemyEngine.match(components: ["木", "木", "木"], in: alchemyCatalog)?.id, "sen")
check("invalid combo returns nil", RadicalAlchemyEngine.match(components: ["人", "人"], in: alchemyCatalog) == nil)
let partners = RadicalAlchemyEngine.compatiblePartners(for: ["木"], in: alchemyCatalog)
check("compatible partners of 木 includes 人 and 木", partners.contains("人") && partners.contains("木"))

reportAndExit("CoreTests")
