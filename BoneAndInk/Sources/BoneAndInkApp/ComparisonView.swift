import SwiftUI
import BoneAndInkCore
import BoneAndInkUI

/// 屏 3：拆字积木与部首家族。本阶段用目录内已标注的 formula/related 构建家族网。
struct ComparisonView: View {
    let glyphs: [Glyph]
    @Binding var selectedGlyph: Glyph?
    @Environment(\.bnInkTheme) private var theme
    @State private var rootId = "mu"

    private var root: Glyph? { glyphs.first { $0.id == rootId } ?? glyphs.first }

    private var family: [Glyph] {
        guard let root else { return [] }
        let parts = Set(root.formula.map(\.hanzi))
        return glyphs.filter { glyph in
            glyph.id != root.id &&
            (glyph.related.contains(root.hanzi) ||
             glyph.formula.contains { parts.contains($0.hanzi) })
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let root {
                    VStack(spacing: 10) {
                        Text("RADICAL SANDBOX")
                            .font(.caption.weight(.semibold))
                            .tracking(1.4)
                            .foregroundStyle(theme.inkSecondary)
                        HStack(spacing: 10) {
                            ForEach(root.formula, id: \.hanzi) { part in
                                Text(part.hanzi)
                                    .font(.system(size: 32, weight: .light, design: .serif))
                                    .frame(width: 56, height: 56)
                                    .background(theme.card, in: RoundedRectangle(cornerRadius: 10))
                                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(theme.hairline, lineWidth: 0.5))
                            }
                            Image(systemName: "arrow.left.and.right")
                                .foregroundStyle(theme.cinnabar)
                            Button { selectedGlyph = root } label: {
                                Text(root.hanzi)
                                    .font(.system(size: 32, weight: .light, design: .serif))
                                    .frame(width: 56, height: 56)
                                    .background(theme.card, in: RoundedRectangle(cornerRadius: 10))
                                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(theme.cinnabar, lineWidth: 1))
                            }
                            .buttonStyle(PressScaleButtonStyle())
                        }
                        Text("\(root.hanzi) · \(root.meaning)")
                            .font(.subheadline)
                            .foregroundStyle(theme.inkSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(16)
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("SAME FAMILY")
                        .font(.caption.weight(.semibold))
                        .tracking(1.4)
                        .foregroundStyle(theme.inkSecondary)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 88))], spacing: 10) {
                        ForEach(glyphs, id: \.id) { glyph in
                            Button { rootId = glyph.id } label: {
                                VStack(spacing: 4) {
                                    Text(glyph.hanzi)
                                        .font(.system(size: 28, weight: .light, design: .serif))
                                    Text(glyph.meaning)
                                        .font(.caption2)
                                        .lineLimit(1)
                                }
                                .foregroundStyle(glyph.id == rootId ? theme.cinnabar : theme.ink)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(theme.card, in: RoundedRectangle(cornerRadius: 10))
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(theme.hairline, lineWidth: 0.5))
                            }
                            .buttonStyle(PressScaleButtonStyle())
                        }
                    }
                    if family.isEmpty {
                        Text("No derived characters indexed yet.")
                            .font(.footnote)
                            .foregroundStyle(theme.inkSecondary)
                    } else {
                        Text(family.map(\.hanzi).joined(separator: " · "))
                            .font(.subheadline)
                            .foregroundStyle(theme.celadon)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .background(theme.background.ignoresSafeArea())
        .navigationTitle("Radicals")
    }
}
