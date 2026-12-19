import SwiftUI
import BoneAndInkCore
import BoneAndInkUI

/// “找到你的字”三题本地小测试：情绪 / 五行 / 品格。
/// 纯本地计分：按 80 字目录的类别、释义与拼音关键词匹配；无网络、无账号、无追踪。
struct FindYourGlyphView: View {
    let glyphs: [Glyph]
    var onOpen: (Glyph) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.bnInkTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var step = 0
    @State private var answers: [QuizOption] = []
    @State private var result: Glyph?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                if step >= Self.questions.count {
                    if let result {
                        resultCard(result)
                            .transition(reduceMotion ? .identity : .opacity.combined(with: .scale(scale: 0.96)))
                    } else {
                        Text("No characters available right now.")
                            .font(.footnote)
                            .foregroundStyle(theme.inkSecondary)
                    }
                } else {
                    questionCard(Self.questions[step], index: step)
                        .id(step)
                        .transition(reduceMotion ? .identity : .asymmetric(
                            insertion: .move(edge: .trailing).combined(with: .opacity),
                            removal: .move(edge: .leading).combined(with: .opacity)
                        ))
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, 32)
        }
        .background(theme.background.ignoresSafeArea())
    }

    // MARK: - 头部

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("FIND YOUR CHARACTER")
                        .font(.caption.weight(.semibold))
                        .tracking(1.4)
                        .foregroundStyle(theme.cinnabar)
                    Text("Three quiet questions. One of 80 characters.")
                        .font(.subheadline)
                        .foregroundStyle(theme.inkSecondary)
                }
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(theme.ink)
                        .frame(width: 32, height: 32)
                        .background(theme.card, in: Circle())
                        .overlay(Circle().stroke(theme.hairline, lineWidth: 0.5))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityLabel("Close")
            }
        }
    }

    // MARK: - 问题

    private func questionCard(_ question: QuizQuestion, index: Int) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("QUESTION \(index + 1) OF \(Self.questions.count)")
                    .font(.caption2.weight(.semibold))
                    .tracking(1.2)
                    .foregroundStyle(theme.cinnabar)
                Spacer()
                Text(question.title)
                    .font(.caption2.weight(.semibold))
                    .tracking(1.2)
                    .foregroundStyle(theme.inkSecondary)
            }
            Text(question.prompt)
                .font(.title3.weight(.medium))
                .foregroundStyle(theme.ink)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 10) {
                ForEach(question.options) { option in
                    Button {
                        choose(option)
                    } label: {
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(option.title)
                                    .font(.headline)
                                    .foregroundStyle(theme.ink)
                                Text(option.detail)
                                    .font(.caption)
                                    .foregroundStyle(theme.inkSecondary)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(theme.inkSecondary)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(theme.card, in: RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(theme.hairline, lineWidth: 0.5))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
            }

            HStack(spacing: 6) {
                ForEach(0..<Self.questions.count, id: \.self) { i in
                    Capsule()
                        .fill(i <= index ? theme.cinnabar : theme.hairline)
                        .frame(height: 3)
                }
            }

            if index > 0 {
                Button {
                    goBack()
                } label: {
                    Label("Back", systemImage: "arrow.left")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(theme.inkSecondary)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressScaleButtonStyle())
            }
        }
    }

    // MARK: - 结果

    private func resultCard(_ glyph: Glyph) -> some View {
        VStack(spacing: 14) {
            Text("YOUR CHARACTER")
                .font(.caption.weight(.semibold))
                .tracking(1.4)
                .foregroundStyle(theme.cinnabar)

            GlyphPathCanvas(
                stage: glyph.stage(for: .seal),
                fallback: glyph.hanzi,
                lineWidth: 1.2,
                fontName: "ShuowenSeal-Regular",
                fontText: glyph.fontText(for: .seal),
                preferFont: true
            )
            .frame(width: 112, height: 112)
            .frame(maxWidth: .infinity)

            Text(glyph.hanzi)
                .font(.system(size: 60, weight: .light, design: .serif))
                .foregroundStyle(theme.ink)

            Text("\(glyph.pinyin) · \(glyph.meaning)")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(theme.inkSecondary)
                .multilineTextAlignment(.center)

            Text("\(glyph.category.displayName.uppercased()) · \(glyph.formula.map(\.hanzi).joined(separator: " + "))")
                .font(.caption2.weight(.semibold))
                .tracking(1.0)
                .foregroundStyle(theme.inkSecondary)

            Button {
                onOpen(glyph)
                dismiss()
            } label: {
                Label("Open \(glyph.hanzi) · \(glyph.meaning)", systemImage: "arrow.right")
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(PressScaleButtonStyle())
            .foregroundStyle(.white)
            .background(theme.cinnabar, in: RoundedRectangle(cornerRadius: 12))

            HStack(spacing: 12) {
                Button {
                    restart()
                } label: {
                    Text("Start over")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(theme.celadon)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                }
                .buttonStyle(PressScaleButtonStyle())

                Button {
                    dismiss()
                } label: {
                    Text("Done")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(theme.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(theme.background, in: RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(theme.hairline, lineWidth: 0.5))
                }
                .buttonStyle(PressScaleButtonStyle())
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .bnInkCardSurface(theme, cornerRadius: 18)
    }

    // MARK: - 流程

    private func choose(_ option: QuizOption) {
        if answers.count > step {
            answers[step] = option
        } else {
            answers.append(option)
        }

        let finish = { (next: Int, matched: Glyph?) in
            step = next
            result = matched
        }

        if step + 1 >= Self.questions.count {
            let matched = Self.bestGlyph(in: glyphs, answers: Array(answers.prefix(Self.questions.count)))
            if reduceMotion {
                finish(Self.questions.count, matched)
            } else {
                withAnimation(BnInkMotion.ritual) {
                    finish(Self.questions.count, matched)
                }
            }
        } else {
            if reduceMotion {
                step += 1
            } else {
                withAnimation(BnInkMotion.snappy) {
                    step += 1
                }
            }
        }
    }

    private func goBack() {
        guard step > 0 else { return }
        if answers.count > step - 1 {
            answers.removeLast(answers.count - (step - 1))
        }
        if reduceMotion {
            step -= 1
        } else {
            withAnimation(BnInkMotion.snappy) {
                step -= 1
            }
        }
    }

    private func restart() {
        answers = []
        if reduceMotion {
            step = 0
            result = nil
        } else {
            withAnimation(BnInkMotion.snappy) {
                step = 0
                result = nil
            }
        }
    }

    // MARK: - 题目与计分

    private struct QuizOption: Identifiable, Hashable {
        let id: String
        let title: String
        let detail: String
        let keywords: [String]
        let pinyin: [String]
        let category: GlyphCategory?
    }

    private struct QuizQuestion: Identifiable {
        let id: String
        let title: String
        let prompt: String
        let options: [QuizOption]
    }

    private static let questions: [QuizQuestion] = [
        QuizQuestion(
            id: "mood",
            title: "MOOD",
            prompt: "What is your mood today?",
            options: [
                QuizOption(
                    id: "calm", title: "Calm", detail: "I want stillness and ease.",
                    keywords: ["peace", "safe", "rest", "harmony", "good", "home"],
                    pinyin: ["an", "he", "xiu"], category: .philosophy
                ),
                QuizOption(
                    id: "spark", title: "Bright & restless", detail: "I want fire and motion.",
                    keywords: ["fire", "sun", "day", "run", "walk", "dance", "drum", "light", "bright", "dawn", "morning"],
                    pinyin: ["ri", "huo", "wu", "gu"], category: .human
                ),
                QuizOption(
                    id: "dream", title: "Quietly reflective", detail: "I am looking inward.",
                    keywords: ["moon", "water", "dream", "night", "evening", "past", "cloud", "eye", "see", "heart", "mind"],
                    pinyin: ["yue", "meng", "ye", "xi"], category: .nature
                ),
                QuizOption(
                    id: "grow", title: "Ready to grow", detail: "I want to begin something.",
                    keywords: ["spring", "life", "grow", "young", "tree", "wood", "forest", "grove", "long", "first"],
                    pinyin: ["chun", "sheng", "mu", "lin", "sen"], category: .seasons
                ),
            ]
        ),
        QuizQuestion(
            id: "element",
            title: "ELEMENT",
            prompt: "Which element draws you?",
            options: [
                QuizOption(
                    id: "wood", title: "Wood & Forest", detail: "Green, bending, alive.",
                    keywords: ["tree", "wood", "forest", "grove", "spring", "silk", "thread", "bow"],
                    pinyin: ["mu", "lin", "sen", "chun", "si"], category: .nature
                ),
                QuizOption(
                    id: "water", title: "Water & Rain", detail: "Cool, flowing, deep.",
                    keywords: ["water", "rain", "river", "stream", "cloud", "snow", "cold", "boat", "night", "moon"],
                    pinyin: ["shui", "yu", "yun", "chuan", "xue", "zhou"], category: .nature
                ),
                QuizOption(
                    id: "fire", title: "Fire & Light", detail: "Warm, quick, radiant.",
                    keywords: ["fire", "sun", "day", "light", "bright", "dawn", "morning", "star", "drum"],
                    pinyin: ["huo", "ri", "guang", "xing", "zhao", "dan", "chen"], category: nil
                ),
                QuizOption(
                    id: "earth", title: "Earth & Stone", detail: "Still, heavy, enduring.",
                    keywords: ["mountain", "stone", "rock", "earth", "soil", "jade", "home", "gate", "room", "cauldron", "jar", "vessel", "year"],
                    pinyin: ["shan", "shi", "tu", "yu", "jia", "men", "nian"], category: .craft
                ),
            ]
        ),
        QuizQuestion(
            id: "quality",
            title: "QUALITY",
            prompt: "Which quality do you value most?",
            options: [
                QuizOption(
                    id: "wisdom", title: "Wisdom", detail: "Seeing clearly.",
                    keywords: ["wisdom", "see", "eye", "words", "speech", "mind", "past", "first", "before", "clarity", "bright"],
                    pinyin: ["zhi", "jian", "yan", "xin", "mu", "xian", "ming"], category: .philosophy
                ),
                QuizOption(
                    id: "courage", title: "Courage", detail: "Standing your ground.",
                    keywords: ["danger", "height", "great", "big", "run", "walk", "bow", "knife", "drum", "stand", "protect", "chariot", "conduct"],
                    pinyin: ["da", "li", "zou", "xing", "gong", "dao", "bao", "wei"], category: .human
                ),
                QuizOption(
                    id: "harmony", title: "Harmony", detail: "Living well together.",
                    keywords: ["harmony", "peace", "friend", "good", "family", "home", "safe", "bless", "pray", "like", "ancestral", "protect"],
                    pinyin: ["he", "an", "you", "hao", "jia", "zhu", "zong", "bao"], category: .philosophy
                ),
                QuizOption(
                    id: "beauty", title: "Beauty", detail: "Delight in form.",
                    keywords: ["beauty", "jade", "silk", "thread", "clothing", "joy", "music", "dance", "auspicious", "light", "spring"],
                    pinyin: ["mei", "yu", "si", "yi", "le", "xi", "wu", "ji"], category: nil
                ),
            ]
        ),
    ]

    /// 单字得分：释义整词命中 +3、拼音（去声调）整音节命中 +3、类别命中 +2。
    private static func score(_ glyph: Glyph, answers: [QuizOption]) -> Int {
        let words = Set(
            glyph.meaning
                .lowercased()
                .split(whereSeparator: { !$0.isLetter })
                .map(String.init)
        )
        let pinyinForms = Set(([glyph.pinyin] + glyph.pinyinAlt).map(foldedPinyin))
        var total = 0
        for option in answers {
            for keyword in option.keywords where words.contains(keyword) {
                total += 3
            }
            for token in option.pinyin where pinyinForms.contains(token) {
                total += 3
            }
            if option.category == glyph.category {
                total += 2
            }
        }
        return total
    }

    /// 最高分字；同分按 id 字典序取先者，保证结果确定。
    private static func bestGlyph(in glyphs: [Glyph], answers: [QuizOption]) -> Glyph? {
        var best: Glyph?
        var bestScore = -1
        for glyph in glyphs.sorted(by: { $0.id < $1.id }) {
            let value = score(glyph, answers: answers)
            if value > bestScore {
                bestScore = value
                best = glyph
            }
        }
        return best
    }

    private static func foldedPinyin(_ raw: String) -> String {
        raw.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .lowercased()
    }
}
