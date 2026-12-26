import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Fullscreen "hold the phone up" card. This is the last metre of the trip:
/// the driver or a passer-by reads the Chinese name and address without the
/// traveller having to pronounce anything.
struct TaxiCardView: View {
    let place: Place
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var speaker = SpeechSpeaker()
    @State private var copied = false
    @State private var previousBrightness: CGFloat?
    @ScaledMetric(relativeTo: .largeTitle) private var nameSize: CGFloat = 64
    @ScaledMetric(relativeTo: .title2) private var romanisedNameSize: CGFloat = 24
    @ScaledMetric(relativeTo: .title) private var addressSize: CGFloat = 34
    @ScaledMetric(relativeTo: .title) private var addressCompactSize: CGFloat = 26
    @ScaledMetric(relativeTo: .subheadline) private var hintSize: CGFloat = 15
    @ScaledMetric(relativeTo: .body) private var metroSize: CGFloat = 18
    @ScaledMetric(relativeTo: .headline) private var phraseSize: CGFloat = 16
    @ScaledMetric(relativeTo: .footnote) private var receiptSize: CGFloat = 13

    private var chineseName: String { place.nameZh?.isEmpty == false ? place.nameZh! : place.name }
    /// 地址里有没有汉字：包里的 39 条 address 目前全是英文路名，这条决定
    /// 语音念什么、以及卡片要不要说明「这是给你看的英文」。
    private var hasChineseAddress: Bool { Self.containsChinese(place.address) }
    private var copyText: String {
        [chineseName, place.address]
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }

    /// One line that is always on screen: what was handed to the synthesizer,
    /// or why the audio session refused it.
    private var speechReceipt: String {
        if let sessionError = speaker.sessionError { return "Audio error: \(sessionError)" }
        if let lastSpoken = speaker.lastSpoken { return "Spoken: \(lastSpoken)" }
        return "Tap a phrase to hear it"
    }

    static func containsChinese(_ text: String) -> Bool {
        text.unicodeScalars.contains { (0x4E00...0x9FFF).contains($0.value) }
    }

    /// Driver phrase chips stay readable for both sides of the window: the
    /// Chinese is what the driver hears, the English tells the traveller what
    /// they are about to say. The spoken string stays pure Chinese so `zh-CN`
    /// never attempts to pronounce Latin letters.
    private struct DriverPhrase: Identifiable {
        let chinese: String
        let english: String
        var id: String { chinese }
        var label: String { "\(chinese) · \(english)" }
    }

    private static let driverPhrases: [DriverPhrase] = [
        DriverPhrase(chinese: "请打表", english: "Meter"),
        DriverPhrase(chinese: "请不要绕路", english: "No detour"),
        DriverPhrase(chinese: "请靠边停车", english: "Stop here"),
        DriverPhrase(chinese: "可以扫码支付", english: "Scan to pay"),
    ]

    /// Only Han characters are handed to the `zh-CN` voice: it spells Latin
    /// road names letter by letter, which sounds broken to a driver.
    private var chineseSpeechText: String {
        [chineseName, hasChineseAddress ? place.address : nil]
            .compactMap { $0 }
            .filter { Self.containsChinese($0) }
            .joined(separator: "，")
    }

    private var canSpeakChinese: Bool { !chineseSpeechText.isEmpty }

    /// When the bundled record has no Chinese name or address, degrade to the
    /// English voice instead of calling `speak("")` and leaving a dead button.
    private var englishSpeechText: String {
        [chineseName, place.address]
            .filter { !$0.isEmpty && !Self.containsChinese($0) }
            .joined(separator: ". ")
    }

    private var speechButtonTitle: String {
        canSpeakChinese ? "Speak" : "Speak English"
    }

    var body: some View {
        ZStack {
            Color(hex: "0F1216").ignoresSafeArea()

            VStack(spacing: 0) {
                header
                readout
                actions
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
            // Asked on appearance, the system rating sheet lands on top of the
            // screen the traveller is holding out to a driver and eats every tap
            // under it. Ask only once the card is gone.
            ReviewGate.recordTaxiCardUsed()
        }
        // A full-screen cover does not disappear when the phone locks or the
        // traveller switches apps — without this the screen keeps burning at
        // 100% brightness in the background. Restore on `.inactive`/`.background`
        // and re-brighten when the card is back in front.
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
    }

    private var header: some View {
        HStack {
            Text("SHOW YOUR DRIVER")
                .font(DesignSystem.Typeface.overline)
                .tracking(1.8)
                .foregroundStyle(.white.opacity(0.6))
            Spacer()
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.7))
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityLabel("Close")
        }
        .padding(.horizontal, DesignSystem.Space.lg)
        .padding(.top, DesignSystem.Space.md)
    }

    /// The name and address scroll when they cannot fit, so the phrase chips and
    /// the action row stay inside the window and tappable — `SurvivalSOSView`
    /// splits the same way. On a tall screen the block is still centred.
    private var readout: some View {
        GeometryReader { canvas in
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: DesignSystem.Space.lg) {
                    // Display sizes stay far above body copy, but scale with
                    // Dynamic Type so a metre-away readout also serves low vision.
                    Text(chineseName)
                        .font(.system(size: nameSize, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(3)
                        .minimumScaleFactor(0.3)
                        .fixedSize(horizontal: false, vertical: true)

                    if place.nameZh?.isEmpty == false {
                        Text(place.name)
                            .font(.system(size: romanisedNameSize, weight: .medium))
                            .foregroundStyle(.white.opacity(0.75))
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Divider()
                        .overlay(.white.opacity(0.2))

                    // 有中文地址时这一行才是司机要看的；没有时英文照旧显示，但把话说明白，
                    // 别让旅客举着一行司机读不懂的路名以为已经传达清楚了。
                    Text(place.address)
                        .font(.system(size: hasChineseAddress ? addressSize : addressCompactSize, weight: .semibold))
                        .foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                    if !hasChineseAddress {
                        Text("This address is in English — for the driver, use the Chinese name above.")
                            .font(.system(size: hintSize))
                            .foregroundStyle(.white.opacity(0.6))
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if let metro = place.metro, !metro.isEmpty {
                        Text(metro)
                            .font(.system(size: metroSize, weight: .regular))
                            .foregroundStyle(.white.opacity(0.6))
                    }
                }
                .padding(.horizontal, DesignSystem.Space.lg)
                .frame(maxWidth: .infinity, minHeight: canvas.size.height, alignment: .center)
            }
        }
    }

    private var actions: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(Self.driverPhrases) { phrase in
                        let spoken = speaker.lastSpoken == phrase.chinese
                        Button {
                            Haptic.selection()
                            speaker.speak(phrase.chinese)
                        } label: {
                            HStack(spacing: 6) {
                                if spoken {
                                    Image(systemName: "speaker.wave.2.fill")
                                }
                                Text(phrase.label)
                            }
                            .font(.system(size: phraseSize, weight: .semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(Capsule().fill(.white.opacity(spoken ? 0.32 : 0.12)))
                            .foregroundStyle(.white)
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        .accessibilityIdentifier("taxi.phrase.\(phrase.chinese)")
                    }
                }
            }

            // 语音在模拟器里、以及在机身静音拨片下都是听不见的，所以把刚发出去的句子
            // 写回屏幕：旅客能确认按对了哪一句，模拟器走查也有个可断言的锚点。
            // 这一行始终存在（没念过时是提示语），走查断言的是它的内容变化，
            // 而不是「某个元素是否出现」——后者分不清按钮没生效还是文案没渲染。
            Text(speechReceipt)
                .font(.system(size: receiptSize))
                .foregroundStyle(speaker.sessionError == nil ? Color.white.opacity(0.6) : Color(hex: "D9A45C"))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("taxi.lastSpoken")

            HStack(spacing: DesignSystem.Space.sm) {
                Button {
                    // 只把含汉字的片段交给 zh-CN 语音：念英文路名时它会逐字母
                    // 拼读，司机听不懂，旅客还以为是发音功能坏了。整条记录
                    // 都没有汉字时退到英文语音，而不是把空串交给合成器装死。
                    if canSpeakChinese {
                        speaker.speak(chineseSpeechText)
                    } else {
                        speaker.speak(englishSpeechText, language: "en-US")
                    }
                } label: {
                    Label(speechButtonTitle, systemImage: "speaker.wave.2.fill")
                        .font(DesignSystem.Typeface.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Capsule().fill(.white))
                        .foregroundStyle(Color(hex: "12161A"))
                }
                .buttonStyle(PressScaleButtonStyle())
                .disabled(!canSpeakChinese && englishSpeechText.isEmpty)
                .accessibilityIdentifier("taxi.speak")

                Button {
                    #if canImport(UIKit)
                    UIPasteboard.general.string = copyText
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
                        .padding(.vertical, 16)
                        .background(Capsule().stroke(.white.opacity(0.4), lineWidth: 1))
                        .foregroundStyle(.white)
                }
                .buttonStyle(PressScaleButtonStyle())
            }
        }
        .padding(.horizontal, DesignSystem.Space.lg)
        .padding(.top, DesignSystem.Space.md)
        .padding(.bottom, DesignSystem.Space.md)
    }
}
