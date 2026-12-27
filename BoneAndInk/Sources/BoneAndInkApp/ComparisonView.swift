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
    private enum WorkspaceMode: String, CaseIterable, Identifiable {
        case alchemy
        case browse
        var id: String { rawValue }
        var title: LocalizedStringKey {
            switch self {
            case .alchemy: return "Alchemy"
            case .browse: return "Browse"
            }
        }
    }

    @State private var workspaceMode: WorkspaceMode = .alchemy
    @State private var placedRadicals: [String] = []
    @State private var alchemyUseOracleFont = false
    @State private var alchemyShowHints = false
    @State private var discoveredGlyph: Glyph?
    @State private var alchemyMismatch = false
    @AppStorage("boneandink.alchemy.discovered") private var discoveredIDsRaw: String = ""

    // 默认用免费合体字 休（人+木）
    @State private var rootId = "xiu"
    @State private var showingPaywall = false
    @State private var browseCategory: GlyphCategory?
    @State private var browseStructure: BrowseStructure = .all
    @ScaledMetric(relativeTo: .title2) private var headingSize: CGFloat = 26
    @ScaledMetric(relativeTo: .body) private var formulaChipSize: CGFloat = 56
    @ScaledMetric(relativeTo: .title2) private var formulaGlyphSize: CGFloat = 32
    @ScaledMetric(relativeTo: .title3) private var familyGlyphSize: CGFloat = 24
    @ScaledMetric(relativeTo: .body) private var familyChipSize: CGFloat = 52
    @ScaledMetric(relativeTo: .title2) private var browseGlyphSize: CGFloat = 28
    @ScaledMetric(relativeTo: .body) private var filterMinHeight: CGFloat = 44

    private let limits = BnInkPlanLimits()

    private enum BrowseStructure: String, CaseIterable, Identifiable {
        case all, compound, single
        var id: String { rawValue }
        var title: LocalizedStringKey {
            switch self {
            case .all: return "All"
            case .compound: return "Compound"
            case .single: return "Single"
            }
        }
    }

    // 组合手势状态（用索引而非汉字标识，避免 林/森 这类同形部件冲突）
    @State private var selectedPartIndex: Int?
    @State private var dragIndex: Int?
    @State private var dragOffset: CGSize = .zero
    @State private var dragLocation: CGPoint?
    @State private var targetFrame: CGRect = .zero
    @State private var combinedPart: FormulaPart?
    @State private var inkProgress: CGFloat = 0

    private var root: Glyph? { glyphs.first { $0.id == rootId } ?? glyphs.first }

    private var filteredBrowseGlyphs: [Glyph] {
        glyphs.filter { glyph in
            if let browseCategory, glyph.category != browseCategory { return false }
            switch browseStructure {
            case .all: return true
            case .compound: return glyph.formula.count >= 2
            case .single: return glyph.formula.count == 1
            }
        }
    }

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
        ScrollViewReader { proxy in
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
                    .id("radicalTop")

                    workspaceModePicker

                    if workspaceMode == .alchemy {
                        alchemyWorkspace
                    } else if let root {
                        sandbox(for: root, proxy: proxy)
                        familySection(root: root, proxy: proxy)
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
        }
        .sheet(isPresented: $showingPaywall) {
            PaywallView(glyphs: glyphs)
                .applyTheme(theme)
        }
    }

    // MARK: - 造字砚台（Radical Alchemy）

    private var discoveredIDs: Set<String> {
        Set(discoveredIDsRaw.split(separator: ",").map(String.init))
    }

    private var craftableCount: Int {
        RadicalAlchemyEngine.craftableGlyphs(in: glyphs).count
    }

    private var paletteRadicals: [String] {
        RadicalAlchemyEngine.paletteRadicals(in: glyphs)
    }

    private var compatiblePartners: Set<String> {
        guard alchemyShowHints, !placedRadicals.isEmpty else { return [] }
        return RadicalAlchemyEngine.compatiblePartners(for: placedRadicals, in: glyphs)
    }

    private var workspaceModePicker: some View {
        HStack(spacing: 4) {
            ForEach(WorkspaceMode.allCases) { mode in
                let isOn = workspaceMode == mode
                Button {
                    guard !isOn else { return }
                    workspaceMode = mode
                    GlyphHaptics.shared.ratchet()
                } label: {
                    Text(mode.title)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(isOn ? theme.background : theme.inkSecondary)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(isOn ? theme.ink : Color.clear, in: Capsule())
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(4)
        .background(theme.card, in: Capsule())
        .overlay(Capsule().stroke(theme.hairline, lineWidth: 0.5))
    }

    private var alchemyWorkspace: some View {
        VStack(alignment: .leading, spacing: 16) {
            // 砚台区：放置 2–3 枚部件进行真实探索合字
            VStack(spacing: 14) {
                HStack {
                    Text("INKSTONE · 造字砚台")
                        .font(.caption.weight(.semibold))
                        .tracking(1.4)
                        .foregroundStyle(theme.cinnabar)
                    Spacer()
                    Text("Discovered \(discoveredIDs.count) / \(craftableCount)")
                        .font(.caption2.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(theme.inkSecondary)
                }

                // 3 槽宣纸砚台（严格按索引标识，绝不因 木+木+木 碰撞）
                HStack(spacing: 10) {
                    ForEach(0..<3, id: \.self) { slot in
                        if placedRadicals.indices.contains(slot) {
                            let part = placedRadicals[slot]
                            Button {
                                removePlacedRadical(at: slot)
                            } label: {
                                Text(part)
                                    .font(alchemyUseOracleFont ? .custom("Oracular", size: 32) : .custom("BnInkKai", size: 32))
                                    .foregroundStyle(theme.ink)
                                    .frame(width: 68, height: 68)
                                    .background(theme.background, in: RoundedRectangle(cornerRadius: BnInkRadius.chip))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: BnInkRadius.chip)
                                            .stroke(theme.cinnabar.opacity(0.65), lineWidth: 1)
                                    )
                            }
                            .buttonStyle(PressScaleButtonStyle())
                            .accessibilityLabel("Remove \(part)")
                        } else {
                            RoundedRectangle(cornerRadius: BnInkRadius.chip)
                                .strokeBorder(theme.hairline, style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                                .frame(width: 68, height: 68)
                                .overlay {
                                    Text(slot < 2 ? "+" : "·")
                                        .font(.title3)
                                        .foregroundStyle(theme.inkSecondary.opacity(0.45))
                                }
                        }
                    }
                }
                .padding(.vertical, 6)

                if let found = discoveredGlyph {
                    alchemyDiscoveryCard(found)
                } else if alchemyMismatch {
                    Text("No classical character combines these parts — try another pairing.")
                        .font(.caption)
                        .foregroundStyle(theme.cinnabar)
                        .multilineTextAlignment(.center)
                } else {
                    Text(placedRadicals.isEmpty
                         ? "Tap 2 or 3 radical blocks below to craft a real character."
                         : "Add another radical — or tap a placed block to remove it.")
                        .font(.caption)
                        .foregroundStyle(theme.inkSecondary)
                        .multilineTextAlignment(.center)
                }

                HStack(spacing: 10) {
                    Button {
                        alchemyShowHints.toggle()
                        GlyphHaptics.shared.ratchet()
                    } label: {
                        Label(alchemyShowHints ? "Hide Hint" : "Hint", systemImage: "lightbulb")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(alchemyShowHints ? theme.background : theme.celadon)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 40)
                            .background(alchemyShowHints ? theme.celadon : theme.background, in: Capsule())
                            .overlay(Capsule().stroke(theme.celadon.opacity(0.45), lineWidth: 0.75))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .disabled(placedRadicals.isEmpty)

                    Button {
                        alchemyUseOracleFont.toggle()
                        GlyphHaptics.shared.ratchet()
                    } label: {
                        Text(alchemyUseOracleFont ? "Modern Script" : "Oracle Script")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(theme.inkSecondary)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 40)
                            .background(theme.background, in: Capsule())
                            .overlay(Capsule().stroke(theme.hairline, lineWidth: 0.5))
                    }
                    .buttonStyle(PressScaleButtonStyle())

                    Spacer(minLength: 0)

                    if !placedRadicals.isEmpty {
                        Button {
                            clearInkstone()
                        } label: {
                            Text("Clear")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(theme.cinnabar)
                                .frame(minWidth: 44, minHeight: 40)
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }
                }
            }
            .padding(16)
            .bnInkCardSurface(theme, cornerRadius: BnInkRadius.card)

            // 部首印块盘（全部支持单手轻点放置，无障碍友好）
            VStack(alignment: .leading, spacing: 10) {
                Text("RADICAL BLOCKS")
                    .font(.caption.weight(.semibold))
                    .tracking(1.4)
                    .foregroundStyle(theme.inkSecondary)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 56), spacing: 8)], spacing: 8) {
                    ForEach(Array(paletteRadicals.enumerated()), id: \.offset) { _, radical in
                        let hinted = compatiblePartners.contains(radical)
                        Button {
                            placeRadical(radical)
                        } label: {
                            Text(radical)
                                .font(alchemyUseOracleFont ? .custom("Oracular", size: 24) : .custom("BnInkKai", size: 24))
                                .foregroundStyle(hinted ? theme.celadon : theme.ink)
                                .frame(maxWidth: .infinity, minHeight: 52)
                                .background(
                                    hinted ? theme.celadon.opacity(0.14) : theme.card,
                                    in: RoundedRectangle(cornerRadius: BnInkRadius.chip)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: BnInkRadius.chip)
                                        .stroke(hinted ? theme.celadon : theme.hairline, lineWidth: hinted ? 1.2 : 0.5)
                                )
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        .disabled(placedRadicals.count >= 3)
                        .accessibilityLabel("Place radical \(radical)")
                    }
                }
            }
        }
    }

    private func alchemyDiscoveryCard(_ glyph: Glyph) -> some View {
        let unlocked = limits.isUnlocked(glyph: glyph, proUnlocked: store.isUnlocked)
        return VStack(spacing: 10) {
            HStack(spacing: 10) {
                Text(glyph.hanzi)
                    .font(.custom("BnInkKai", size: 46))
                    .foregroundStyle(theme.cinnabar)
                VStack(alignment: .leading, spacing: 2) {
                    Text("CRAFTED · 已得")
                        .font(.caption2.weight(.bold))
                        .tracking(1.3)
                        .foregroundStyle(theme.cinnabar)
                    Text("\(glyph.pinyin) · \(glyph.meaning)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(theme.ink)
                    Text(glyph.formula.map(\.hanzi).joined(separator: " + ") + " = " + glyph.hanzi)
                        .font(.caption2)
                        .foregroundStyle(theme.inkSecondary)
                }
                Spacer(minLength: 0)
            }
            Text(glyph.insight)
                .font(.caption)
                .foregroundStyle(theme.inkSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                if unlocked {
                    selectedGlyph = glyph
                } else {
                    showingPaywall = true
                }
            } label: {
                Label(
                    unlocked ? "Open \(glyph.hanzi) · full evolution" : "Unlock \(glyph.hanzi) · full evolution",
                    systemImage: unlocked ? "arrow.up.right" : "lock.fill"
                )
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(theme.cinnabarButtonForeground)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(theme.cinnabar, in: RoundedRectangle(cornerRadius: BnInkRadius.chip))
            }
            .buttonStyle(PressScaleButtonStyle())
        }
        .padding(14)
        .background(theme.background, in: RoundedRectangle(cornerRadius: BnInkRadius.card))
        .overlay(RoundedRectangle(cornerRadius: BnInkRadius.card).stroke(theme.cinnabar.opacity(0.45), lineWidth: 1))
    }

    private func placeRadical(_ radical: String) {
        guard placedRadicals.count < 3 else { return }
        placedRadicals.append(radical)
        alchemyMismatch = false
        evaluateInkstone()
    }

    private func removePlacedRadical(at index: Int) {
        guard placedRadicals.indices.contains(index) else { return }
        placedRadicals.remove(at: index)
        alchemyMismatch = false
        discoveredGlyph = nil
        evaluateInkstone()
    }

    private func clearInkstone() {
        placedRadicals = []
        discoveredGlyph = nil
        alchemyMismatch = false
        alchemyShowHints = false
    }

    private func evaluateInkstone() {
        guard placedRadicals.count >= 2 else {
            discoveredGlyph = nil
            return
        }
        if let matched = RadicalAlchemyEngine.match(components: placedRadicals, in: glyphs) {
            discoveredGlyph = matched
            alchemyMismatch = false
            GlyphHaptics.shared.ratchet()
            var saved = discoveredIDs
            if saved.insert(matched.id).inserted {
                discoveredIDsRaw = saved.sorted().joined(separator: ",")
            }
        } else if placedRadicals.count >= 3 {
            discoveredGlyph = nil
            alchemyMismatch = true
        } else {
            discoveredGlyph = nil
            let partners = RadicalAlchemyEngine.compatiblePartners(for: placedRadicals, in: glyphs)
            alchemyMismatch = partners.isEmpty
        }
    }

    // MARK: - 部首沙盒

    private func sandbox(for root: Glyph, proxy: ScrollViewProxy) -> some View {
        VStack(spacing: 10) {
            Text("RADICAL SANDBOX")
                .font(.caption.weight(.semibold))
                .tracking(1.4)
                .foregroundStyle(theme.inkSecondary)

            if root.formula.count == 1 {
                singleRootSandbox(root, proxy: proxy)
            } else {
                compoundSandbox(root)
            }

            openDetailButton(root)
        }
        .frame(maxWidth: .infinity)
        .padding(16)
        .bnInkCardSurface(theme, cornerRadius: BnInkRadius.card)
        .animation(reduceMotion ? nil : BnInkMotion.snappy, value: combinedPart)
        .animation(reduceMotion ? nil : BnInkMotion.snappy, value: selectedPartIndex)
    }

    @ViewBuilder
    private func compoundSandbox(_ root: Glyph) -> some View {
        // 森/众 等三部件字在 SE 2（内容宽 303pt）会顶出卡面：>=3 件时缩到约 46pt、间距 4pt。
        let compact = root.formula.count >= 3
        let chipSize: CGFloat = compact ? formulaChipSize * 0.82 : formulaChipSize
        let chipFont: CGFloat = compact ? formulaGlyphSize * 0.82 : formulaGlyphSize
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
    }

    /// 独体字没有可拆部件：不再展示 [木] → [木] 自指拖放区，改为「独体字根」+ 派生字。
    private func singleRootSandbox(_ root: Glyph, proxy: ScrollViewProxy) -> some View {
        let derivatives = family
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Text(root.hanzi)
                    .font(.system(size: formulaGlyphSize, weight: .light, design: .serif))
                    .foregroundStyle(theme.ink)
                    .frame(width: formulaChipSize, height: formulaChipSize)
                    .background(theme.card, in: RoundedRectangle(cornerRadius: BnInkRadius.chip))
                    .overlay(
                        RoundedRectangle(cornerRadius: BnInkRadius.chip)
                            .stroke(theme.hairline, lineWidth: 0.5)
                    )
                VStack(alignment: .leading, spacing: 3) {
                    Text("Single-component root")
                        .font(.caption.weight(.semibold))
                        .tracking(1.2)
                        .foregroundStyle(theme.cinnabar)
                    Text("\(root.hanzi) · \(root.meaning)")
                        .font(.subheadline)
                        .foregroundStyle(theme.inkSecondary)
                    Text("It cannot be split into parts.")
                        .font(.caption)
                        .foregroundStyle(theme.inkSecondary)
                }
                Spacer(minLength: 0)
            }

            if derivatives.isEmpty {
                Text("No derived characters indexed yet.")
                    .font(.caption)
                    .foregroundStyle(theme.inkSecondary)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Derived characters")
                        .font(.caption.weight(.semibold))
                        .tracking(1.2)
                        .foregroundStyle(theme.inkSecondary)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: familyChipSize), spacing: 8)], alignment: .leading, spacing: 8) {
                        ForEach(derivatives, id: \.id) { glyph in
                            familyGlyphChip(glyph, proxy: proxy)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
        .accessibilityLabel(Text("\(root.hanzi), \(root.meaning) — target"))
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

    private func familySection(root: Glyph, proxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: 22) {
            // 独体字的派生字已在 singleRootSandbox 展示同一数据源，不再同屏重复；
            // BROWSE ALL 保留，否则选中独体字后无法再切到其他字。
            if root.formula.count != 1 {
                VStack(alignment: .leading, spacing: 10) {
                    Text("SAME FAMILY · \(root.hanzi)")
                        .font(.caption.weight(.semibold))
                        .tracking(1.4)
                        .foregroundStyle(theme.inkSecondary)
                    if family.isEmpty {
                        BnInkEmptyHint(glyph: root.hanzi, message: "No derived characters indexed yet.")
                    } else {
                        // 原来这行只是朱砂色文字，看着能点、点了没反应；改成真正的芯片网格。
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: familyChipSize), spacing: 8)], alignment: .leading, spacing: 8) {
                            ForEach(family, id: \.id) { glyph in
                                familyGlyphChip(glyph, proxy: proxy)
                            }
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("BROWSE ALL \(filteredBrowseGlyphs.count)")
                    .font(.caption.weight(.semibold))
                    .tracking(1.4)
                    .foregroundStyle(theme.inkSecondary)

                browseFilters

                if filteredBrowseGlyphs.isEmpty {
                    BnInkEmptyHint(glyph: "字", message: "No characters match these filters.")
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 88))], spacing: 10) {
                        ForEach(filteredBrowseGlyphs, id: \.id) { glyph in
                            Button {
                                selectRoot(glyph.id, proxy: proxy)
                            } label: {
                                VStack(spacing: 4) {
                                    Text(glyph.hanzi)
                                        .font(.system(size: browseGlyphSize, weight: .light, design: .serif))
                                    Text(glyph.meaning)
                                        .font(.caption2)
                                        .lineLimit(1)
                                }
                                .foregroundStyle(glyph.id == rootId ? theme.cinnabar : theme.ink)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(theme.card, in: RoundedRectangle(cornerRadius: BnInkRadius.card))
                                .overlay(RoundedRectangle(cornerRadius: BnInkRadius.card).stroke(theme.hairline, lineWidth: 0.5))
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
    }

    private var browseFilters: some View {
        VStack(alignment: .leading, spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    browseFilterChip(LocalizedStringKey("All"), isOn: browseCategory == nil) {
                        browseCategory = nil
                    }
                    ForEach(GlyphCategory.allCases, id: \.self) { category in
                        browseFilterChip(LocalizedStringKey(category.displayName), isOn: browseCategory == category) {
                            browseCategory = category
                        }
                    }
                }
            }
            HStack(spacing: 6) {
                ForEach(BrowseStructure.allCases) { option in
                    browseFilterChip(option.title, isOn: browseStructure == option) {
                        browseStructure = option
                    }
                }
            }
        }
    }

    private func browseFilterChip(
        _ title: LocalizedStringKey,
        isOn: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(isOn ? theme.background : theme.inkSecondary)
                .padding(.horizontal, 12)
                .frame(minHeight: filterMinHeight)
                .background(isOn ? theme.ink : theme.card, in: Capsule())
                .overlay(Capsule().stroke(isOn ? Color.clear : theme.hairline, lineWidth: 0.5))
                .contentShape(Capsule())
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func familyGlyphChip(_ glyph: Glyph, proxy: ScrollViewProxy) -> some View {
        let unlocked = limits.isUnlocked(glyph: glyph, proUnlocked: store.isUnlocked)
        return Button {
            selectRoot(glyph.id, proxy: proxy)
        } label: {
            VStack(spacing: 2) {
                Text(glyph.hanzi)
                    .font(.system(size: familyGlyphSize, weight: .light, design: .serif))
                Text(glyph.pinyin)
                    .font(.caption2.weight(.medium))
            }
            .foregroundStyle(unlocked ? theme.celadon : theme.inkSecondary)
            .frame(width: familyChipSize, height: familyChipSize)
            .background(theme.card, in: RoundedRectangle(cornerRadius: BnInkRadius.card))
            .overlay(RoundedRectangle(cornerRadius: BnInkRadius.card).stroke(theme.hairline, lineWidth: 0.5))
            .overlay(alignment: .topTrailing) {
                if !unlocked {
                    Image(systemName: "lock.fill")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(theme.inkSecondary)
                        .padding(5)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityLabel("\(glyph.hanzi), \(glyph.meaning)")
    }

    private func selectRoot(_ id: String, proxy: ScrollViewProxy) {
        guard id != rootId else { return }
        rootId = id
        targetFrame = .zero
        resetCombine()
        // 从 80 字网格选字后回到页面顶部，直接看到新的部首沙盒。
        if reduceMotion {
            proxy.scrollTo("radicalTop", anchor: .top)
        } else {
            withAnimation(BnInkMotion.snappy) {
                proxy.scrollTo("radicalTop", anchor: .top)
            }
        }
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
