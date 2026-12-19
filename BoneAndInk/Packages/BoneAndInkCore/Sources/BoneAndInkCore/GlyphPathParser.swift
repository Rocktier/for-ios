import Foundation

// MARK: - SVG path 解析（渲染线稿用）

/// 把 SVG path 拆成「指令 + 数值参数」序列，供 App 侧 `GlyphPathRenderer` 描线。
/// 纯数据、无 UI 依赖。只支持大写指令（本字库即大写）。
public enum GlyphPathParser {

    public struct Command: Sendable, Equatable {
        public let letter: Character
        public let values: [Double]

        public init(letter: Character, values: [Double]) {
            self.letter = letter
            self.values = values
        }
    }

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
}
