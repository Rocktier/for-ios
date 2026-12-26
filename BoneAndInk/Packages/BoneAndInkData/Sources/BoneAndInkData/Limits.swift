import Foundation
import BoneAndInkCore

/// 商业化裁剪（红线：无订阅制，一次性买断）。
/// 免费 = 15 个核心基础字 + Daily Glyph Widget；
/// Pro = 80 字全目录 + 部首图谱 + 无水印导出 + 双主题。
public struct BnInkPlanLimits: Sendable, Equatable {
    public let freeGlyphCount: Int
    public let totalCatalogCount: Int

    public init(freeGlyphCount: Int = 15, totalCatalogCount: Int = 80) {
        self.freeGlyphCount = freeGlyphCount
        self.totalCatalogCount = totalCatalogCount
    }

    /// 字是否对当前档位可见（proUnlocked 与 glyph.free 一起判定）。
    public func isUnlocked(glyph: Glyph, proUnlocked: Bool) -> Bool {
        proUnlocked || glyph.free
    }

    /// 免费层可见的 15 字（保持目录顺序）。
    public func freeGlyphs(in glyphs: [Glyph]) -> [Glyph] {
        glyphs.filter(\.free)
    }

    /// 状态行文案（`15 of 80 characters free`）。
    public func freeStatusLine(in glyphs: [Glyph]) -> String {
        bnLocalizedFormat("%lld of %lld characters free", freeCount(in: glyphs), glyphs.count)
    }

    private func freeCount(in glyphs: [Glyph]) -> Int {
        glyphs.lazy.filter(\.free).count
    }
}
