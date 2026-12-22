import SwiftUI
import BoneAndInkCore
import BoneAndInkData
import BoneAndInkUI

/// 屏 3：拆字积木与部首家族。本阶段用目录内已标注的 formula/related 构建家族网。
/// 组合手势：拖动（或先点选再点目标）把部首积木叠到目标字上，触发朱砂墨晕扩散与棘轮反馈。
struct ComparisonView: View {
    let glyphs: [Glyph]
    @Binding var selectedGlyph: Glyph?
    @Environment(\.bnInkTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(StoreManager.self) private var store
    @State private var rootId = "mu"
    @State private var showingPaywall = false
    @ScaledMetric(relativeTo: .title2) private var headingSize: CGFloat = 26

    private let limits = BnInkPlanLimits()

    // 组合手势状态（用索引而非汉字标识，避免 林/森 这类同形部件冲突）
    @State private var selectedPartIndex: Int?
    @State private var dragIndex: Int?
    @State private var dragOffset: CGSize = .zero
    @State private var dragLocation: CGPoint?
    @State private var targetFrame: CGRect = .zero
    @State private var combinedPart: FormulaPart?
    @State private var inkProgress: CGFloat = 0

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
                VStack(alignment: .leading, spacing: 5) {
                    Text("Radicals")
                        .font(.system(size: headingSize, design: .serif))
                        .foregroundStyle(theme.ink)
                    Text("The parts inside a Chinese character — and the families they build")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(theme.inkSecondary)
                }
                if let root {
                    sandbox(for: root)
                    familySection(root: root)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, BnRootLayout.tabBarClearance)
        }
        .background {
            ZStack {
                theme.background.ignoresSafeArea()
                BnInkPaperGrain()
            }
        }
        .bnInkTopScrollFade(theme)
        .sheet(isPresented: $showingPaywall) {
            PaywallView(glyphs: glyphs)
                .applyTheme(theme)
        }
    }

    // MARK: - 部首沙盒

    private func sandbox(for root: Glyph) -> some View {
        VStack(spacing: 10) {
            Text("RADICAL SANDBOX")
                .font(.caption.weight(.semibold))
                .tracking(1.4)
                .foregroundStyle(theme.inkSecondary)

            // 森/众 等三部件字在 SE 2（内容宽 303pt）会顶出卡面：>=3 件时缩到 46pt、间距 4pt。
            let compact = root.formula.count >= 3
            let chipSize: CGFloat = compact ? 46 : 56
            let chipFont: CGFloat = compact ? 26 : 32
            HStack(spacing: compact ? 4 : 8) {
                ForEach(Array(root.formula.enumerated()), id: \.offset) { index, part in
                    if index > 0 {
                        Text("+")
                            .font((compact ? Font.caption2 : Font.caption).weight(.semibold))
                            .foregroundStyle(theme.inkSecondary)
                    }
                    partChip(part, index: index, root: root, size: chipSize, fontSize: chipFont)
                }
                Image(systemName: "arrow.right")
                    .font((compact ? Font.caption : Font.footnote).weight(.semibold))
                    .foregroundStyle(theme.cinnabar)
                targetChip(root, size: chipSize, fontSize: chipFont)
            }
            .coordinateSpace(name: "sandbox")
            .onPreferenceChange(TargetFramePreferenceKey.self) { targetFrame = $0 }

            Text("\(root.hanzi) · \(root.meaning)")
                .font(.subheadline)
                .foregroundStyle(theme.inkSecondary)

            if let combinedPart {
                combinedBanner(combinedPart, root: root)
            } else {
                Text(selectedPartIndex == nil
                     ? "Drag a chip onto the target — or tap a chip, then the target."
                     : "Tap the target to combine.")
                    .font(.caption)
                    .foregroundStyle(theme.inkSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }

            openDetailButton(root)
        }
        .frame(maxWidth: .infinity)
        .padding(16)
        .bnInkCardSurface(theme, cornerRadius: BnInkRadius.card)
        .animation(reduceMotion ? nil : BnInkMotion.snappy, value: combinedPart)
        .animation(reduceMotion ? nil : BnInkMotion.snappy, value: selectedPartIndex)
    }

    private var isDraggingTowardTarget: Bool {
        guard let dragLocation, !targetFrame.isEmpty else { return false }
        return targetFrame.insetBy(dx: -10, dy: -10).contains(dragLocation)
    }

    private func isOverTarget(_ location: CGPoint) -> Bool {
        guard !targetFrame.isEmpty else { return false }
        return targetFrame.insetBy(dx: -10, dy: -10).contains(location)
    }

    private func partChip(_ part: FormulaPart, index: Int, root: Glyph, size: CGFloat, fontSize: CGFloat) -> some View {
        let isDragging = dragIndex == index
        let isSelected = selectedPartIndex == index
        return Text(part.hanzi)
            .font(.system(size: fontSize, weight: .light, design: .serif))
            .foregroundStyle(isSelected || isDragging ? theme.cinnabar : theme.ink)
            .frame(width: size, height: size)
            .background(theme.card, in: RoundedRectangle(cornerRadius: BnInkRadius.chip))
            .overlay(
                RoundedRectangle(cornerRadius: BnInkRadius.chip)
                    .stroke(isSelected ? theme.cinnabar : theme.hairline, lineWidth: isSelected ? 1 : 0.5)
            )
            .scaleEffect(isDragging ? 1.09 : 1)
            .shadow(
                color: isDragging ? theme.ink.opacity(theme.appearance == .dark ? 0.35 : 0.16) : .clear,
                radius: isDragging ? 12 : 0,
                x: 0,
                y: isDragging ? 6 : 0
            )
            .offset(isDragging ? dragOffset : .zero)
            .zIndex(isDragging ? 2 : 0)
            .contentShape(RoundedRectangle(cornerRadius: BnInkRadius.chip))
            .onTapGesture {
                select(index)
            }
            .gesture(
                DragGesture(minimumDistance: 6, coordinateSpace: .named("sandbox"))
                    .onChanged { value in
                        dragIndex = index
                        dragOffset = value.translation
                        dragLocation = value.location
                    }
                    .onEnded { value in
                        let landed = isOverTarget(value.location)
                        dragIndex = nil
                        dragOffset = .zero
                        dragLocation = nil
                        if landed {
                            combine(part, index: index)
                        } else {
                            select(index)
                        }
                    }
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(part.hanzi), \(part.meaning)")
            .accessibilityHint("Drag onto the target, or tap to select")
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction {
                select(index)
            }
    }

    private func targetChip(_ root: Glyph, size: CGFloat, fontSize: CGFloat) -> some View {
        let isCombined = combinedPart != nil
        let isHighlighted = isCombined || isDraggingTowardTarget || selectedPartIndex != nil
        return Button {
            let index = selectedPartIndex ?? (root.formula.isEmpty ? nil : 0)
            guard let index, root.formula.indices.contains(index) else { return }
            combine(root.formula[index], index: index)
        } label: {
            ZStack {
                inkSpread
                Text(root.hanzi)
                    .font(.system(size: fontSize, weight: .light, design: .serif))
                    .foregroundStyle(isCombined ? theme.cinnabar : theme.ink)
            }
            .frame(width: size, height: size)
            .background(theme.card, in: RoundedRectangle(cornerRadius: BnInkRadius.chip))
            .overlay(
                RoundedRectangle(cornerRadius: BnInkRadius.chip)
                    .stroke(theme.cinnabar.opacity(isHighlighted ? 1 : 0.55), lineWidth: isCombined ? 1.6 : 1)
            )
            .scaleEffect(isCombined || isDraggingTowardTarget ? 1.06 : 1)
            .background(
                GeometryReader { geo in
                    Color.clear.preference(
                        key: TargetFramePreferenceKey.self,
                        value: geo.frame(in: .named("sandbox"))
                    )
                }
            )
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel("\(root.hanzi), \(root.meaning) — target")
        .accessibilityHint("Combine the selected radical chip")
    }

    /// 墨晕扩散：朱砂 + 淡墨两团由小放大并淡出。
    @ViewBuilder
    private var inkSpread: some View {
        if inkProgress > 0 && inkProgress < 1.001 {
            ZStack {
                Circle()
                    .fill(theme.cinnabar.opacity(0.42 * (1 - inkProgress)))
                    .frame(width: 44, height: 44)
                    .scaleEffect(0.5 + inkProgress * 1.9)
                Circle()
                    .fill(theme.ink.opacity(0.22 * (1 - inkProgress)))
                    .frame(width: 30, height: 30)
                    .scaleEffect(0.6 + inkProgress * 1.4)
            }
            .allowsHitTesting(false)
        }
    }

    private func combinedBanner(_ part: FormulaPart, root: Glyph) -> some View {
        HStack(spacing: 10) {
            Label("Combined · \(part.hanzi) → \(root.hanzi)", systemImage: "checkmark.seal.fill")
                .font(.footnote.weight(.medium))
                .foregroundStyle(theme.cinnabar)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            Button {
                resetCombine()
            } label: {
                Text("Reset")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(theme.celadon)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityLabel("Reset combination")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(theme.cinnabar.opacity(0.08), in: Capsule())
        .overlay(Capsule().stroke(theme.cinnabar.opacity(0.3), lineWidth: 0.5))
    }

    /// 沙盒只预览部件关系；三时代演化、说文与导出仍在详情页，付费字走同一道墙。
    private func openDetailButton(_ root: Glyph) -> some View {
        let unlocked = limits.isUnlocked(glyph: root, proUnlocked: store.isUnlocked)
        return Button {
            if unlocked {
                selectedGlyph = root
            } else {
                showingPaywall = true
            }
        } label: {
            Label(unlocked ? "Open \(root.hanzi) · full evolution" : "Unlock \(root.hanzi) · full evolution",
                  systemImage: unlocked ? "arrow.up.right" : "lock.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(unlocked ? theme.celadon : theme.inkSecondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(theme.card, in: RoundedRectangle(cornerRadius: BnInkRadius.card))
                .overlay(RoundedRectangle(cornerRadius: BnInkRadius.card).stroke(theme.hairline, lineWidth: 0.5))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleButtonStyle())
    }

    private func select(_ index: Int) {
        selectedPartIndex = selectedPartIndex == index ? nil : index
    }

    private func combine(_ part: FormulaPart, index: Int) {
        selectedPartIndex = index
        if reduceMotion {
            combinedPart = part
            inkProgress = 0
            return
        }
        GlyphHaptics.shared.ratchet()
        combinedPart = part
        inkProgress = 0
        withAnimation(.easeOut(duration: 0.75)) {
            inkProgress = 1
        }
    }

    private func resetCombine() {
        if reduceMotion {
            selectedPartIndex = nil
            combinedPart = nil
            inkProgress = 0
            dragIndex = nil
            dragOffset = .zero
            dragLocation = nil
        } else {
            withAnimation(.easeInOut(duration: 0.25)) {
                selectedPartIndex = nil
                combinedPart = nil
                inkProgress = 0
                dragIndex = nil
                dragOffset = .zero
                dragLocation = nil
            }
        }
    }

    // MARK: - 同族字

    private func familySection(root: Glyph) -> some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 10) {
                Text("SAME FAMILY · \(root.hanzi)")
                    .font(.caption.weight(.semibold))
                    .tracking(1.4)
                    .foregroundStyle(theme.inkSecondary)
                if family.isEmpty {
                    BnInkEmptyHint(glyph: root.hanzi, message: "No derived characters indexed yet.")
                } else {
                    // 原来这行只是朱砂色文字，看着能点、点了没反应；改成真正的芯片网格。
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 52), spacing: 8)], alignment: .leading, spacing: 8) {
                        ForEach(family, id: \.id) { glyph in
                            Button {
                                selectRoot(glyph.id)
                            } label: {
                                VStack(spacing: 2) {
                                    Text(glyph.hanzi)
                                        .font(.system(size: 24, weight: .light, design: .serif))
                                    Text(glyph.pinyin)
                                        .font(.caption2.weight(.medium))
                                }
                                .foregroundStyle(theme.celadon)
                                .frame(width: 52, height: 52)
                                .background(theme.card, in: RoundedRectangle(cornerRadius: BnInkRadius.chip))
                                .overlay(RoundedRectangle(cornerRadius: BnInkRadius.chip).stroke(theme.hairline, lineWidth: 0.5))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(PressScaleButtonStyle())
                            .accessibilityLabel("\(glyph.hanzi), \(glyph.meaning)")
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("BROWSE ALL \(glyphs.count)")
                    .font(.caption.weight(.semibold))
                    .tracking(1.4)
                    .foregroundStyle(theme.inkSecondary)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 88))], spacing: 10) {
                    ForEach(glyphs, id: \.id) { glyph in
                        Button {
                            selectRoot(glyph.id)
                        } label: {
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
                            .background(theme.card, in: RoundedRectangle(cornerRadius: BnInkRadius.chip))
                            .overlay(RoundedRectangle(cornerRadius: BnInkRadius.chip).stroke(theme.hairline, lineWidth: 0.5))
                            .overlay(alignment: .topTrailing) {
                                if !limits.isUnlocked(glyph: glyph, proUnlocked: store.isUnlocked) {
                                    Image(systemName: "lock.fill")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(theme.inkSecondary)
                                        .padding(6)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }
                }
            }
        }
    }

    private func selectRoot(_ id: String) {
        guard id != rootId else { return }
        rootId = id
        targetFrame = .zero
        resetCombine()
    }
}

/// 目标字芯片在 `sandbox` 坐标空间里的真实 frame；拖放命中只认它，不靠写死的位移阈值。
private struct TargetFramePreferenceKey: PreferenceKey {
    static let defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        let next = nextValue()
        if !next.isEmpty { value = next }
    }
}
