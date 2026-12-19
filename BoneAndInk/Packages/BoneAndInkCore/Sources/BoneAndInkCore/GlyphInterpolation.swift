import Foundation

// MARK: - 古文字形矢量插值（Phase 2 渲染引擎）

/// 纯数据、无 UI 依赖的时间轴形变引擎。
///
/// 设计取舍：只有 command 结构与参数个数完全一致的两条 path 才能逐参数线性插值；
/// 结构不同时返回 nil，由上层做交叉淡入（绝不猜测拓扑，避免画出错误字形）。
public enum GlyphInterpolation {

    public struct Command: Sendable, Equatable {
        public let letter: Character
        public let values: [Double]

        public init(letter: Character, values: [Double]) {
            self.letter = letter
            self.values = values
        }
    }

    /// 解析 SVG path 为「指令 + 数值参数」序列。仅支持大写指令（本字库即大写）。
    public static func parse(_ source: String) -> [Command] {
        var result: [Command] = []
        var letter: Character?
        var values: [Double] = []
        var token = ""

        func flushToken() {
            if !token.isEmpty, let value = Double(token) { values.append(value) }
            token = ""
        }
        func commit() {
            flushToken()
            if let letter { result.append(Command(letter: letter, values: values)) }
            values = []
        }

        for ch in source {
            if ch.isLetter {
                if letter != nil { commit() }
                letter = ch
            } else if ch.isNumber || ch == "." || ch == "-" || ch == "+" {
                token.append(ch)
            } else {
                flushToken()
            }
        }
        commit()
        return result
    }

    /// 结构一致时返回插值后的 path；结构不一致返回 nil（上层回退交叉淡入）。
    public static func interpolate(_ from: String, to: String, progress: Double) -> String? {
        let a = parse(from)
        let b = parse(to)
        guard a.count == b.count, !a.isEmpty else { return nil }

        let t = min(max(progress, 0), 1)
        var out = ""
        for (x, y) in zip(a, b) {
            guard x.letter == y.letter, x.values.count == y.values.count else { return nil }
            out.append(x.letter)
            for (index, av) in x.values.enumerated() {
                let value = av + (y.values[index] - av) * t
                if index > 0 { out.append(",") }
                out.append(String(format: "%.2f", value))
            }
            out.append(" ")
        }
        return out.trimmingCharacters(in: .whitespaces)
    }
}

/// 舞台形变入口：把相邻时代的 SVG 轮廓交给插值引擎。
public enum GlyphMorph {
    /// 仅在真正处于两档之间时返回形变 path；端点返回 nil（UI 用 opacity 交叉淡入）。
    ///
    /// 端点必须是 nil：详情页的滑杆落在整档上，若此时仍返回插值结果，`GlyphPathCanvas`
    /// 的 `pathOverride` 分支会永远压过字库分支，三档就全都画成手绘 SVG 线稿而非真字形。
    public static func path(from: GlyphStage?, to: GlyphStage?, progress: Double) -> String? {
        guard progress > 0, progress < 1 else { return nil }
        guard let fromPath = from?.svgPath, let toPath = to?.svgPath else { return nil }
        return GlyphInterpolation.interpolate(fromPath, to: toPath, progress: progress)
    }
}
