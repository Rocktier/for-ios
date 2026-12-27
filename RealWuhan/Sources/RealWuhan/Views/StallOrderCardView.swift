import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// 过早点菜举牌卡（Guozao Counter Mode）：
/// 沿用 TaxiCard / SurvivalSOS 的瑞士急救牌高对比视觉，解决外国游客站在热干面/豆皮摊前
/// 怎么点份数、提忌口（不要辣/微辣/不要香菜/打包）的最后 1 米痛点。100% 离线，零网络。
struct StallOrderCardView: View {
    let dishTitle: String
    var priceRange: String? = nil
    var spiceLevel: String? = nil
    var relatedPlace: Place? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var speaker = SpeechSpeaker()

    @State private var quantity: Int = 1
    @State private var selectedModifiers: Set<DietaryModifier> = []
    @State private var previousBrightness: CGFloat?
    @State private var copied = false
    @State private var showingTaxi = false

    @ScaledMetric(relativeTo: .largeTitle) private var orderZhSize: CGFloat = 44
    @ScaledMetric(relativeTo: .title3) private var orderEnSize: CGFloat = 18

    private var dishZh: String { StallOrderBuilder.extractChineseDishName(from: dishTitle) }
    private var dishEn: String { StallOrderBuilder.extractEnglishDishName(from: dishTitle) }

    private var builtOrder: (chinese: String, english: String) {
        StallOrderBuilder.buildSpeechAndCard(
            dishZh: dishZh,
            dishEn: dishEn,
            quantity: quantity,
            modifiers: Array(selectedModifiers)
        )
    }

    var body: some View {
        ZStack {
            Color(hex: "0F1216").ignoresSafeArea()

            VStack(spacing: 0) {
                header

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: DesignSystem.Space.lg) {
                        orderReadoutCard
                        quantityBar
                        modifierGrid
                    }
                    .padding(.horizontal, DesignSystem.Space.lg)
                    .padding(.top, DesignSystem.Space.md)
                    .padding(.bottom, DesignSystem.Space.lg)
                }

                bottomActions
            }
        }
        .onAppear {
            #if canImport(UIKit)
            previousBrightness = UIScreen.main.brightness
            UIScreen.main.brightness = 1.0
            #endif
        }
        .onDisappear {
            speaker.stop()
            #if canImport(UIKit)
            if let previousBrightness { UIScreen.main.brightness = previousBrightness }
            previousBrightness = nil
            #endif
        }
        .onChange(of: scenePhase) { _, newPhase in
            #if canImport(UIKit)
            switch newPhase {
            case .active:
                if previousBrightness != nil { UIScreen.main.brightness = 1.0 }
            case .inactive, .background:
                if let previousBrightness { UIScreen.main.brightness = previousBrightness }
            @unknown default:
                break
            }
            #endif
        }
        .fullScreenCover(isPresented: $showingTaxi) {
            if let relatedPlace {
                TaxiCardView(place: relatedPlace)
            }
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("SHOW THE STALL · 点菜板")
                    .font(DesignSystem.Typeface.overline)
                    .tracking(1.6)
                    .foregroundStyle(.white.opacity(0.65))
                if let priceRange, !priceRange.isEmpty {
                    Text(priceRange)
                        .font(DesignSystem.Typeface.caption2)
                        .foregroundStyle(Color(hex: "E0A854"))
                }
            }
            Spacer()
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.8))
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(.white.opacity(0.12)))
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityLabel("Close order card")
            .accessibilityIdentifier("stallOrder.close")
        }
        .padding(.horizontal, DesignSystem.Space.lg)
        .padding(.top, DesignSystem.Space.md)
        .padding(.bottom, DesignSystem.Space.xs)
    }

    /// 固定黑字白卡高对比区：烈日或蒸气缭绕的早点摊也能一米外看清。
    private var orderReadoutCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(builtOrder.chinese)
                .font(.system(size: orderZhSize, weight: .heavy))
                .foregroundStyle(Color(hex: "1E1B18"))
                .minimumScaleFactor(0.45)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("stallOrder.zhText")

            Divider()
                .overlay(Color(hex: "1E1B18").opacity(0.12))

            Text(builtOrder.english)
                .font(.system(size: orderEnSize, weight: .medium))
                .foregroundStyle(Color(hex: "5C554E"))
                .fixedSize(horizontal: false, vertical: true)

            if let spiceLevel, !spiceLevel.isEmpty {
                Label("Typical spice: \(spiceLevel)", systemImage: "flame")
                    .font(DesignSystem.Typeface.caption)
                    .foregroundStyle(Color(hex: "8F5D14"))
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.white)
        )
    }

    private var quantityBar: some View {
        HStack(spacing: 10) {
            Text("PORTIONS · 份数")
                .font(DesignSystem.Typeface.overline)
                .tracking(1.3)
                .foregroundStyle(.white.opacity(0.65))
            Spacer()
            ForEach([1, 2, 3], id: \.self) { count in
                let selected = quantity == count
                Button {
                    Haptic.selection()
                    quantity = count
                } label: {
                    Text("\(count) 份")
                        .font(DesignSystem.Typeface.subheadline.weight(.bold))
                        .frame(minWidth: 56, minHeight: 44)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(selected ? Color.white : Color.white.opacity(0.12))
                        )
                        .foregroundStyle(selected ? Color(hex: "12161A") : Color.white)
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityIdentifier("stallOrder.qty.\(count)")
            }
        }
    }

    private var modifierGrid: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("PREFERENCES · 忌口与打包")
                .font(DesignSystem.Typeface.overline)
                .tracking(1.3)
                .foregroundStyle(.white.opacity(0.65))

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(DietaryModifier.allCases) { mod in
                    let active = selectedModifiers.contains(mod)
                    Button {
                        Haptic.selection()
                        if active {
                            selectedModifiers.remove(mod)
                        } else {
                            if let conflict = mod.conflictsWith {
                                selectedModifiers.remove(conflict)
                            }
                            selectedModifiers.insert(mod)
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(mod.chinese)
                                .font(DesignSystem.Typeface.subheadline.weight(.bold))
                            Text(mod.english)
                                .font(DesignSystem.Typeface.caption2)
                                .opacity(0.8)
                        }
                        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(active ? DesignSystem.accent : Color.white.opacity(0.12))
                        )
                        .foregroundStyle(Color.white)
                    }
                    .buttonStyle(PressScaleButtonStyle())
                    .accessibilityIdentifier("stallOrder.mod.\(mod.rawValue)")
                }
            }
        }
    }

    private var bottomActions: some View {
        VStack(spacing: DesignSystem.Space.sm) {
            if let relatedPlace {
                Button {
                    Haptic.selection()
                    showingTaxi = true
                } label: {
                    Label("Taxi to \(relatedPlace.name)", systemImage: "car.fill")
                        .font(DesignSystem.Typeface.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Capsule().fill(.white.opacity(0.14)))
                        .foregroundStyle(.white)
                }
                .buttonStyle(PressScaleButtonStyle())
            }

            HStack(spacing: DesignSystem.Space.sm) {
                Button {
                    Haptic.selection()
                    speaker.speak(builtOrder.chinese, language: "zh-CN")
                } label: {
                    Label("Speak Chinese", systemImage: "speaker.wave.2.fill")
                        .font(DesignSystem.Typeface.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(Capsule().fill(.white))
                        .foregroundStyle(Color(hex: "12161A"))
                }
                .buttonStyle(PressScaleButtonStyle())
                .accessibilityIdentifier("stallOrder.speak")

                Button {
                    #if canImport(UIKit)
                    UIPasteboard.general.string = builtOrder.chinese
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    #endif
                    copied = true
                    Task {
                        try? await Task.sleep(nanoseconds: 1_500_000_000)
                        copied = false
                    }
                } label: {
                    Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                        .font(DesignSystem.Typeface.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(Capsule().stroke(.white.opacity(0.4), lineWidth: 1))
                        .foregroundStyle(.white)
                }
                .buttonStyle(PressScaleButtonStyle())
            }
        }
        .padding(.horizontal, DesignSystem.Space.lg)
        .padding(.top, DesignSystem.Space.sm)
        .padding(.bottom, DesignSystem.Space.md)
    }
}

/// 挂在 Food Guide 每道菜下方的「Point & Order」触发按钮：
/// 自动尝试按菜品描述与已核验的 `places.json` 匹配街区（绝不编造任何地点），点击弹出全屏点菜举牌卡。
struct FoodStallOrderTrigger: View {
    let item: FoodItem
    @State private var showingCard = false
    @State private var matchedPlace: Place?

    var body: some View {
        Button {
            Haptic.selection()
            showingCard = true
        } label: {
            Label("Point & Order · 点菜板", systemImage: "hand.point.up.left.fill")
                .font(DesignSystem.Typeface.caption.weight(.semibold))
                .foregroundStyle(DesignSystem.textOnAccent)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .frame(minHeight: 44)
                .background(
                    RoundedRectangle(cornerRadius: DesignSystem.Radius.sm, style: .continuous)
                        .fill(DesignSystem.accent)
                )
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityIdentifier("food.pointAndOrder.\(item.id)")
        .task {
            guard matchedPlace == nil else { return }
            let places = await ContentClient.shared.offlineFirstPlaces()
            let haystack = "\(item.title) \(item.body) \((item.tips ?? []).joined(separator: " "))".lowercased()
            matchedPlace = places.first { place in
                haystack.contains(place.name.lowercased())
                    || (place.nameZh.map { !$0.isEmpty && haystack.contains($0.lowercased()) } ?? false)
            }
        }
        .fullScreenCover(isPresented: $showingCard) {
            StallOrderCardView(
                dishTitle: item.title,
                priceRange: item.priceRange,
                spiceLevel: item.spiceLevel,
                relatedPlace: matchedPlace
            )
        }
    }
}
