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

    private let categories: [GlyphCategory] = [.nature, .human, .craft, .philosophy, .seasons]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                hero
                bento
                statusLine
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .background(theme.background.ignoresSafeArea())
        .navigationTitle("Bone & Ink")
    }

    private var hero: some View {
        Group {
            if let glyph = dailyGlyph {
                VStack(alignment: .leading, spacing: 12) {
                    Text("GLYPH OF THE DAY")
                        .font(.caption.weight(.semibold))
                        .tracking(1.4)
                        .foregroundStyle(theme.cinnabar)
                    HStack(spacing: 16) {
                        GlyphPathCanvas(stage: glyph.stage(for: .oracle), fallback: glyph.hanzi)
                            .frame(width: 92, height: 92)
                            .background(theme.card, in: RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(theme.hairline, lineWidth: 0.5))
                        VStack(alignment: .leading, spacing: 6) {
                            Text(glyph.hanzi)
                                .font(.system(size: 40, weight: .light, design: .serif))
                                .foregroundStyle(theme.ink)
                            Text(glyph.meaning)
                                .font(.subheadline)
                                .foregroundStyle(theme.inkSecondary)
                            Button("Explore evolution") { selectedGlyph = glyph }
                                .buttonStyle(PressScaleButtonStyle())
                                .foregroundStyle(theme.celadon)
                        }
                    }
                }
                .padding(16)
                .background(theme.card, in: RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(theme.hairline, lineWidth: 0.5))
            }
        }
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
