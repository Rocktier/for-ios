import SwiftUI
import BoneAndInkCore
import BoneAndInkData
import BoneAndInkUI

struct GlyphHomeView: View {
    let glyphs: [Glyph]
    let dailyGlyph: Glyph?
    @Binding var selectedGlyph: Glyph?
    @Binding var showingPaywall: Bool
    @Environment(\.bnInkTheme) private var theme
    @Environment(StoreManager.self) private var store
    @State private var showingFinder = false

    private let categories: [GlyphCategory] = [.nature, .human, .craft, .philosophy, .seasons]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text(bnInkSlogan)
                    .font(.caption.weight(.medium))
                    .tracking(0.3)
                    .foregroundStyle(theme.inkSecondary)
                hero
                findCharacterEntry
                bento
                if !store.isUnlocked { unlockBanner }
                statusLine
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .background(theme.background.ignoresSafeArea())
        .sheet(isPresented: $showingFinder) {
            FindYourGlyphView(glyphs: glyphs) { glyph in
                selectedGlyph = glyph
            }
            .applyTheme(theme)
        }
    }

    private var findCharacterEntry: some View {
        Button { showingFinder = true } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Find your character")
                        .font(.headline)
                        .foregroundStyle(theme.ink)
                    Text("Three questions · one of 80 characters")
                        .font(.caption)
                        .foregroundStyle(theme.inkSecondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "sparkles")
                    .font(.title3)
                    .foregroundStyle(theme.cinnabar)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.card, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(theme.cinnabar.opacity(0.35), lineWidth: 0.5))
        }
        .buttonStyle(PressScaleButtonStyle())
    }

    private var hero: some View {
        Group {
            if let glyph = dailyGlyph {
                ZStack(alignment: .bottomLeading) {
                    RoundedRectangle(cornerRadius: 20).fill(theme.card)

                    // 用字库自带的四档字形做淡墨底图，不依赖外部插画。
                    HStack(spacing: 0) {
                        ForEach(Array(glyph.stages.enumerated()), id: \.offset) { _, stage in
                            GlyphPathCanvas(
                                stage: stage,
                                fallback: glyph.hanzi,
                                lineWidth: 1.0,
                                fontName: fontName(for: stage.era),
                                fontText: stage.era == .oracle ? glyph.traditional : glyph.hanzi,
                                preferFont: stage.era == .oracle || stage.era == .seal
                            )
                                .opacity(0.10)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 30)
                        }
                    }
                    .padding(.horizontal, 10)

                    LinearGradient(
                        colors: [theme.card.opacity(0.05), theme.card.opacity(0.92), theme.card],
                        startPoint: .top,
                        endPoint: .bottom
                    )

                    VStack(alignment: .leading, spacing: 10) {
                        Text("GLYPH OF THE DAY")
                            .font(.caption.weight(.semibold))
                            .tracking(1.4)
                            .foregroundStyle(theme.cinnabar)
                        HStack(alignment: .bottom, spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(glyph.hanzi)
                                    .font(.system(size: 44, weight: .light, design: .serif))
                                    .foregroundStyle(theme.ink)
                                Text(glyph.meaning)
                                    .font(.subheadline)
                                    .foregroundStyle(theme.inkSecondary)
                            }
                            Spacer()
                            Button {
                                selectedGlyph = glyph
                            } label: {
                                Label("Evolution", systemImage: "arrow.right")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(theme.celadon)
                            }
                            .buttonStyle(PressScaleButtonStyle())
                        }
                    }
                    .padding(18)
                }
                .frame(minHeight: 230)
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .overlay(RoundedRectangle(cornerRadius: 20).stroke(theme.hairline, lineWidth: 0.5))
            }
        }
    }

    private func fontName(for era: GlyphEra) -> String? {
        switch era {
        case .oracle: return "Oracular"
        case .seal: return "ShuowenSeal-Regular"
        default: return nil
        }
    }

    private var unlockBanner: some View {
        Button { showingPaywall = true } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Unlock all 80 characters")
                        .font(.headline)
                    Text("One-time purchase · keep the 15 free ones")
                        .font(.caption)
                        .opacity(0.85)
                }
                Spacer()
                Image(systemName: "lock.open.fill")
                    .font(.title3)
            }
            .foregroundStyle(.white)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.cinnabar, in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(PressScaleButtonStyle())
    }

    private var bento: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("EXPLORE BY THEME")
                .font(.caption.weight(.semibold))
                .tracking(1.4)
                .foregroundStyle(theme.inkSecondary)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(categories, id: \.self) { category in
                    Button {
                        showingPaywall = true
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(category.displayName)
                                .font(.headline)
                                .foregroundStyle(theme.ink)
                            HStack(spacing: 4) {
                                Text("\(GlyphAggregation.count(in: glyphs, category: category))")
                                    .monospacedDigit()
                                Text("characters")
                            }
                            .font(.caption)
                            .foregroundStyle(theme.inkSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .background(theme.card, in: RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(theme.hairline, lineWidth: 0.5))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
            }
        }
    }

    private var statusLine: some View {
        Text(BnInkPlanLimits().freeStatusLine(in: glyphs))
            .font(.footnote)
            .monospacedDigit()
            .foregroundStyle(theme.inkSecondary)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.top, 4)
    }
}
