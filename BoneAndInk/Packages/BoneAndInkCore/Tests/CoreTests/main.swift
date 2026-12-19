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

// ---- 6. 矢量插值引擎 ----

print("Glyph interpolation")
check("identical paths interpolate", GlyphInterpolation.interpolate("M0,0 L10,10", to: "M0,0 L10,10", progress: 0.5) != nil)
check("structure mismatch returns nil",
      GlyphInterpolation.interpolate("M0,0", to: "M0,0 L10,10", progress: 0.5) == nil)
checkEqual("midpoint interpolation",
           GlyphInterpolation.interpolate("M0,0 L10,10", to: "M10,10 L20,20", progress: 0.5) ?? "",
           "M5.00,5.00 L15.00,15.00")
var morphGlyph = g
morphGlyph.stages[0].svgPath = "M0,0 L10,10"
morphGlyph.stages[1].svgPath = "M10,10 L20,20"
check("glyph stage morph uses interpolation",
      GlyphMorph.path(from: morphGlyph.stages[0], to: morphGlyph.stages[1], progress: 0.5) != nil)
check("morph yields to real fonts at rest on a stage",
      GlyphMorph.path(from: morphGlyph.stages[0], to: morphGlyph.stages[1], progress: 0) == nil
        && GlyphMorph.path(from: morphGlyph.stages[0], to: morphGlyph.stages[1], progress: 1) == nil)

reportAndExit("CoreTests")
