import Foundation
import BoneAndInkCore

/// 字库目录：从 SPM 资源包加载 glyphs.json 并做完整性校验。
/// 校验规则即 CI 合同——数据包坏一处，测试红一片，而不是上线后静默缺字。
public enum GlyphCatalog {

    /// 从 Bundle 资源加载（App / 测试同一入口）。
    public static func load(bundle: Bundle? = nil) throws -> [Glyph] {
        let targetBundle = bundle ?? .module
        guard let url = targetBundle.url(forResource: "glyphs", withExtension: "json") else {
            throw CatalogError.resourceMissing
        }
        let data = try Data(contentsOf: url)
        return try load(from: data)
    }

    /// 从内存解码（供 DataTests 用未打包数据与错误用例）。
    public static func load(from data: Data) throws -> [Glyph] {
        let decoder = JSONDecoder()
        let glyphs = try decoder.decode([Glyph].self, from: data)
        return glyphs.sorted { $0.id < $1.id }
    }

    /// 完整性校验：返回全部违规项（空数组 = 数据包合格）。
    public static func validate(_ glyphs: [Glyph], limits: BnInkPlanLimits = .init()) -> [String] {
        var issues: [String] = []
        let total = limits.totalCatalogCount

        if glyphs.count != total {
            issues.append("catalog size \(glyphs.count) != expected \(total)")
        }

        var seen = Set<String>()
        for g in glyphs {
            if !seen.insert(g.id).inserted { issues.append("duplicate id \(g.id)") }
            if g.traditional.isEmpty { issues.append("\(g.id): empty traditional") }
            if g.pinyin.isEmpty { issues.append("\(g.id): empty pinyin") }
            if g.insight.isEmpty { issues.append("\(g.id): empty insight") }
            if g.poemEcho.chinese.isEmpty || g.poemEcho.english.isEmpty { issues.append("\(g.id): empty poemEcho") }
            if g.artwork.generationPrompt.isEmpty { issues.append("\(g.id): empty artwork prompt") }
            if g.formula.isEmpty { issues.append("\(g.id): empty formula") }
            // 四档必须齐且按时间顺序
            let eras = g.stages.map(\.era)
            if eras != GlyphEra.timelineOrder {
                issues.append("\(g.id): stages eras \(eras) != \(GlyphEra.timelineOrder)")
            }
            for s in g.stages where s.svgViewBox.isEmpty {
                issues.append("\(g.id)/\(s.era): empty svgViewBox")
            }
        }

        // 免费层必须恰好 15 字
        let free = glyphs.filter(\.free)
        if free.count != limits.freeGlyphCount {
            issues.append("free count \(free.count) != expected \(limits.freeGlyphCount)")
        }

        // 主题分布（80 = 15+15+15+20+15）
        let expected: [GlyphCategory: Int] = [.nature: 15, .human: 15, .craft: 15, .philosophy: 20, .seasons: 15]
        let counts = GlyphAggregation.countsByCategory(in: glyphs)
        for (cat, want) in expected where counts[cat] != want {
            issues.append("category \(cat.rawValue) count \(counts[cat] ?? 0) != expected \(want)")
        }

        return issues
    }

    public enum CatalogError: Error {
        case resourceMissing
    }
}
