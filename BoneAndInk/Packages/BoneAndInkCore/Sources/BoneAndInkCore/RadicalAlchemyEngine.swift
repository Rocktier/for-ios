import Foundation

/// 造字砚台已发现记录（持久化到本机 UserDefaults，零网络零账号）。
public struct AlchemyDiscovery: Codable, Equatable, Sendable {
    public let glyphId: String
    public let discoveredAt: Date

    public init(glyphId: String, discoveredAt: Date = Date()) {
        self.glyphId = glyphId
        self.discoveredAt = discoveredAt
    }
}

/// 造字砚台纯函数合字查询引擎（支持 2–3 个部件顺序无关的多重集匹配，如 ["木","木"] -> 林，["木","木","木"] -> 森）。
public enum RadicalAlchemyEngine {
    /// 全部可合成目标字（`formula.count >= 2`）。
    public static func craftableGlyphs(in catalog: [Glyph]) -> [Glyph] {
        catalog
            .filter { $0.formula.count >= 2 }
            .sorted { $0.id < $1.id }
    }

    /// 规范化部件数组为多重集签名（顺序无关、保留重复次数，如 林=2×木、森=3×木）。
    private static func multisetKey(_ parts: [String]) -> [String] {
        parts
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .sorted()
    }

    /// 精确匹配当前砚台里 2–3 个部件对应的合体字；无匹配返回 `nil`。
    public static func match(components: [String], in catalog: [Glyph]) -> Glyph? {
        let target = multisetKey(components)
        guard target.count >= 2 else { return nil }
        for glyph in craftableGlyphs(in: catalog) {
            let formulaKey = multisetKey(glyph.formula.map(\.hanzi))
            if formulaKey == target {
                return glyph
            }
        }
        return nil
    }

    /// 温和提示系统：给定砚台已放的部件（多重集子集），返回能继续拼出真实合体字的所有可用搭档部件，
    /// 不直接剧透答案字形。
    public static func compatiblePartners(for placed: [String], in catalog: [Glyph]) -> Set<String> {
        let placedCounts = frequencyMap(placed)
        var partners = Set<String>()
        for glyph in craftableGlyphs(in: catalog) {
            let formulaCounts = frequencyMap(glyph.formula.map(\.hanzi))
            guard isSubMultiset(placedCounts, of: formulaCounts) else { continue }
            for (part, total) in formulaCounts {
                let used = placedCounts[part, default: 0]
                if total > used {
                    partners.insert(part)
                }
            }
        }
        return partners
    }

    /// 砚台部首印块盘候选集：按可合成度降序排列，保证常用核心偏旁排在前面。
    public static func paletteRadicals(in catalog: [Glyph]) -> [String] {
        var freq: [String: Int] = [:]
        for glyph in craftableGlyphs(in: catalog) {
            for part in Set(glyph.formula.map(\.hanzi)) {
                freq[part, default: 0] += 1
            }
        }
        return freq.keys.sorted { lhs, rhs in
            let l = freq[lhs, default: 0]
            let r = freq[rhs, default: 0]
            if l != r { return l > r }
            return lhs < rhs
        }
    }

    private static func frequencyMap(_ items: [String]) -> [String: Int] {
        var map: [String: Int] = [:]
        for item in items {
            let trimmed = item.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            map[trimmed, default: 0] += 1
        }
        return map
    }

    private static func isSubMultiset(_ sub: [String: Int], of sup: [String: Int]) -> Bool {
        for (key, count) in sub {
            if sup[key, default: 0] < count { return false }
        }
        return true
    }
}
