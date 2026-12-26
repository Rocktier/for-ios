import Foundation

// MARK: - Era（3000 年时间轴的四档，顺序即时间顺序）

public enum GlyphEra: String, Codable, Sendable, CaseIterable, Comparable, Hashable {
    case oracle, seal, modern

    /// 拖动滑块时的物理顺序（oracle 最老）。
    public static let timelineOrder: [GlyphEra] = [.oracle, .seal, .modern]

    public var rank: Int { GlyphEra.timelineOrder.firstIndex(of: self) ?? 0 }

    public static func < (lhs: GlyphEra, rhs: GlyphEra) -> Bool { lhs.rank < rhs.rank }

    public var displayLabel: String {
        switch self {
        case .oracle: return "Oracle Bone (~1200 BCE)"
        case .seal:   return "Seal (~220 BCE)"
        case .modern: return "Modern"
        }
    }
}

// MARK: - 舞台阶段（单字在某一时代的形与义）

public struct GlyphStage: Codable, Sendable, Equatable, Hashable {
    public var era: GlyphEra
    public var label: String
    public var note: String
    /// 视口（如 "0 0 100 100"）。svgPath 为 nil 时 UI 回退到现代字形渲染。
    public var svgViewBox: String
    public var svgPath: String?

    public init(era: GlyphEra, label: String, note: String, svgViewBox: String, svgPath: String? = nil) {
        self.era = era
        self.label = label
        self.note = note
        self.svgViewBox = svgViewBox
        self.svgPath = svgPath
    }
}

// MARK: - 拆字公式部件

public struct FormulaPart: Codable, Sendable, Equatable, Hashable {
    public var hanzi: String
    public var meaning: String

    public init(hanzi: String, meaning: String) {
        self.hanzi = hanzi
        self.meaning = meaning
    }
}

// MARK: - 古诗微摘

public struct PoemEcho: Codable, Sendable, Equatable, Hashable {
    public var chinese: String
    public var english: String
    public var author: String

    public init(chinese: String, english: String, author: String) {
        self.chinese = chinese
        self.english = english
        self.author = author
    }
}

// MARK: - 意象插画（ imageName 为 nil 表示插画尚未入库，UI 显示字源轮廓）

public struct GlyphArtwork: Codable, Sendable, Equatable, Hashable {
    public var imageName: String?
    public var visualConcept: String
    public var generationPrompt: String

    public init(imageName: String? = nil, visualConcept: String, generationPrompt: String) {
        self.imageName = imageName
        self.visualConcept = visualConcept
        self.generationPrompt = generationPrompt
    }
}

// MARK: - 五大主题（Bento 网格顺序）

public enum GlyphCategory: String, Codable, Sendable, CaseIterable, Hashable {
    case nature, human, craft, philosophy, seasons

    public var displayName: String {
        switch self {
        case .nature:     return "Nature"
        case .human:      return "Human"
        case .craft:      return "Home & Craft"
        case .philosophy: return "Philosophy"
        case .seasons:    return "Seasons"
        }
    }
}

// MARK: - 《说文解字》条目（shuowen.org，Apache-2.0；只收原文/部首/反切/六书）

public struct ShuowenEntry: Codable, Sendable, Equatable, Hashable {
    /// 说文正体字头，如 朙、萅、秊。
    public var headword: String
    public var text: String
    public var radical: String
    public var fanqie: String
    /// 六书：象形 / 指事 / 会意 / 形声。
    public var liushu: String

    public init(headword: String, text: String, radical: String, fanqie: String, liushu: String) {
        self.headword = headword
        self.text = text
        self.radical = radical
        self.fanqie = fanqie
        self.liushu = liushu
    }

    /// 六书的英文读法，海外用户看得懂；未知值原样返回。
    public var liushuGloss: String {
        switch liushu {
        case "象形": return String(localized: "Pictogram")
        case "指事": return String(localized: "Simple ideogram")
        case "会意": return String(localized: "Compound ideogram")
        case "形声": return String(localized: "Phono-semantic compound")
        default: return liushu
        }
    }
}

// MARK: - 单字主模型

public struct Glyph: Codable, Sendable, Identifiable, Equatable, Hashable {
    public var id: String
    public var hanzi: String
    public var traditional: String
    public var pinyin: String
    /// 多音字其余读音（如 长 cháng/zhǎng）。单音字为空数组。
    public var pinyinAlt: [String]
    public var meaning: String
    public var category: GlyphCategory
    /// 免费层字（首发 15 个核心基础字）。
    public var free: Bool
    public var formula: [FormulaPart]
    public var insight: String
    public var stages: [GlyphStage]
    /// 同源家族/相关字元（可含部首，如 亻——不必然在 80 字目录内）。
    public var related: [String]
    public var poemEcho: PoemEcho
    public var tattooNote: String
    public var artwork: GlyphArtwork
    /// 甲骨字形的白话意象注解（如 "a crescent with a seed of light"）。
    public var intent: String?
    public var shuowen: ShuowenEntry?
    /// 甲骨文渲染用字（Oracular 未收该字繁体时改指可读的异体，如 網→网）。
    public var oracleChar: String?

    public init(
        id: String,
        hanzi: String,
        traditional: String,
        pinyin: String,
        pinyinAlt: [String],
        meaning: String,
        category: GlyphCategory,
        free: Bool,
        formula: [FormulaPart],
        insight: String,
        stages: [GlyphStage],
        related: [String],
        poemEcho: PoemEcho,
        tattooNote: String,
        artwork: GlyphArtwork,
        intent: String? = nil,
        shuowen: ShuowenEntry? = nil,
        oracleChar: String? = nil
    ) {
        self.id = id
        self.hanzi = hanzi
        self.traditional = traditional
        self.pinyin = pinyin
        self.pinyinAlt = pinyinAlt
        self.meaning = meaning
        self.category = category
        self.free = free
        self.formula = formula
        self.insight = insight
        self.stages = stages
        self.related = related
        self.poemEcho = poemEcho
        self.tattooNote = tattooNote
        self.artwork = artwork
        self.intent = intent
        self.shuowen = shuowen
        self.oracleChar = oracleChar
    }

    /// 指定时代的舞台；缺档返回 nil。
    public func stage(for era: GlyphEra) -> GlyphStage? {
        stages.first { $0.era == era }
    }

    /// 该字是否带古形矢量（决定 Glyph/Artwork 胶囊与时间轴渲染路径）。
    public var hasAncientArtwork: Bool {
        stages.contains { $0.svgPath != nil && $0.era != .modern }
    }

    /// 古形字体渲染用字：甲骨优先 `oracleChar`（源字体未收该繁体时的异体），小篆与今字用简体。
    public func fontText(for era: GlyphEra) -> String {
        switch era {
        case .oracle: return oracleChar ?? (traditional.isEmpty ? hanzi : traditional)
        case .seal, .modern: return hanzi
        }
    }
}
