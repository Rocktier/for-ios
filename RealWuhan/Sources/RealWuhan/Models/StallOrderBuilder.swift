import Foundation

/// 过早点菜板忌口与打包选项（纯离线常量，面向武汉本地摊主真实口语）。
enum DietaryModifier: String, CaseIterable, Identifiable, Sendable {
    case noSpicy
    case mildSpicy
    case noCilantro
    case noGarlic
    case noScallion
    case takeaway

    var id: String { rawValue }

    var chinese: String {
        switch self {
        case .noSpicy: return "不要辣"
        case .mildSpicy: return "微辣"
        case .noCilantro: return "不要香菜"
        case .noGarlic: return "不要蒜"
        case .noScallion: return "不要葱"
        case .takeaway: return "打包带走"
        }
    }

    var english: String {
        switch self {
        case .noSpicy: return "No spicy"
        case .mildSpicy: return "Mild spicy"
        case .noCilantro: return "No cilantro"
        case .noGarlic: return "No garlic"
        case .noScallion: return "No scallion"
        case .takeaway: return "Takeaway"
        }
    }

    /// 互斥组：不要辣与微辣同时选时，新选的替换旧的。
    var conflictsWith: DietaryModifier? {
        switch self {
        case .noSpicy: return .mildSpicy
        case .mildSpicy: return .noSpicy
        default: return nil
        }
    }
}

/// 过早点菜板纯逻辑：从现有 `food-guide.json` 标题提取中文菜名，拼接自然摊主口语与英文对照。
struct StallOrderBuilder: Sendable {
    /// 确定性提取括号内中文菜名（如 `"Hot Dry Noodles (热干面)"` → `"热干面"`）。
    /// 支持半角 `()` 与全角 `（）`；若没有汉字则回退完整原题。
    static func extractChineseDishName(from title: String) -> String {
        let patterns = [
            #"\(([^()]*[\u4E00-\u9FFF][^()]*)\)"#,
            #"（([^（）]*[\u4E00-\u9FFF][^（）]*)）"#
        ]
        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern),
               let match = regex.firstMatch(in: title, range: NSRange(title.startIndex..., in: title)),
               let range = Range(match.range(at: 1), in: title) {
                let candidate = title[range].trimmingCharacters(in: .whitespacesAndNewlines)
                if !candidate.isEmpty { return candidate }
            }
        }
        return title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// 提取英文菜名（去掉括号里的中文部分，保留干净英文展示）。
    static func extractEnglishDishName(from title: String) -> String {
        let stripped = title
            .replacingOccurrences(of: #"\s*\([^()]*[\u4E00-\u9FFF][^()]*\)"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"\s*（[^（）]*[\u4E00-\u9FFF][^（）]*）"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return stripped.isEmpty ? title.trimmingCharacters(in: .whitespacesAndNewlines) : stripped
    }

    /// 拼接地道武汉摊主点单口语与英文对照。
    static func buildSpeechAndCard(
        dishZh: String,
        dishEn: String,
        quantity: Int,
        modifiers: [DietaryModifier]
    ) -> (chinese: String, english: String) {
        let count = max(1, min(9, quantity))
        let ordered = DietaryModifier.allCases.filter { modifiers.contains($0) }

        var zhParts: [String] = ["老板，来 \(count) 份\(dishZh)"]
        zhParts.append(contentsOf: ordered.map(\.chinese))
        zhParts.append("谢谢！")

        let dishLabel = count == 1 ? dishEn : "\(count) × \(dishEn)"
        var enParts: [String] = ["Hi, \(dishLabel), please"]
        if !ordered.isEmpty {
            enParts.append(ordered.map(\.english).joined(separator: ", "))
        }
        return (
            chinese: zhParts.joined(separator: "，"),
            english: enParts.joined(separator: " · ")
        )
    }
}
