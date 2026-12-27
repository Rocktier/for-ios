import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// One phrase on the Survival SOS救命卡. Everything is hard-coded so the
/// screen opens instantly and works in airplane mode.
struct SOSPhrase: Identifiable, Equatable {
    let id: String
    let chinese: String
    let english: String
    let spokenChinese: String
    let spokenEnglish: String
    let icon: String

    // 医院与过敏类排在最上面：救人时不能让旅客在菜单底下翻卡片。
    // 迷路与「要去医院」拆成两句，各自的语音只说一件事。
    static let all: [SOSPhrase] = [
        SOSPhrase(
            id: "allergy-peanut",
            chinese: "我对花生过敏",
            english: "Peanut allergy",
            spokenChinese: "我对花生过敏，请不要放花生和花生油，谢谢",
            spokenEnglish: "I am allergic to peanuts. Please do not use peanuts or peanut oil.",
            icon: "exclamationmark.triangle.fill"
        ),
        SOSPhrase(
            id: "allergy-seafood",
            chinese: "我对海鲜过敏",
            english: "Seafood allergy",
            spokenChinese: "我对海鲜过敏，请不要放鱼虾蟹和贝壳类，谢谢",
            spokenEnglish: "I am allergic to seafood. Please do not use fish, shrimp, crab or shellfish.",
            icon: "fish.fill"
        ),
        SOSPhrase(
            id: "hospital",
            chinese: "请带我去医院",
            english: "Take me to a hospital",
            spokenChinese: "请带我去最近的医院，谢谢",
            spokenEnglish: "Please take me to the nearest hospital.",
            icon: "cross.case.fill"
        ),
        SOSPhrase(
            id: "lost",
            chinese: "我迷路了",
            english: "I am lost",
            spokenChinese: "我迷路了，请帮帮我",
            spokenEnglish: "I am lost. Please help me.",
            icon: "mappin.and.ellipse"
        ),
        SOSPhrase(
            id: "meter",
            chinese: "请打表",
            english: "Please use the meter",
            spokenChinese: "师傅，请打表",
            spokenEnglish: "Please use the meter.",
            icon: "gauge.with.dots.needle.67percent"
        ),
        SOSPhrase(
            id: "pay",
            chinese: "支付宝 / 微信扫码",
            english: "Alipay or WeChat QR",
            spokenChinese: "我用支付宝或者微信扫码付款",
            spokenEnglish: "I will pay by Alipay or WeChat QR code.",
            icon: "qrcode"
        ),
        SOSPhrase(
            id: "no-spicy",
            chinese: "不要辣",
            english: "No spicy, please",
            spokenChinese: "请不要放辣",
            spokenEnglish: "No spicy, please.",
            icon: "flame.fill"
        ),
        SOSPhrase(
            id: "no-cilantro",
            chinese: "不要香菜",
            english: "No cilantro, please",
            spokenChinese: "请不要放香菜",
            spokenEnglish: "No cilantro, please.",
            icon: "leaf.fill"
        ),
        // 素食与清真分开，清真要明确念出「清真」并排除猪肉与料酒，
        // 不能混在吃素里。
        SOSPhrase(
            id: "vegetarian",
            chinese: "我吃素",
            english: "Vegetarian",
            spokenChinese: "我吃素，请不要放肉和动物油，谢谢",
            spokenEnglish: "I am vegetarian. Please do not use meat or animal fat.",
            icon: "leaf.circle.fill"
        ),
        SOSPhrase(
            id: "halal",
            chinese: "我只吃清真食品",
            english: "Halal food only",
            spokenChinese: "我只吃清真食品，请不要放猪肉和料酒，谢谢",
            spokenEnglish: "I only eat halal food. Please do not use pork or cooking wine.",
            icon: "fork.knife.circle.fill"
        ),
    ]
}

/// Full-screen救命卡: ten very large bilingual cards for the table, the
/// kitchen or the taxi. Brightness goes to maximum on open (same pattern as
/// `TaxiCardView`) and is restored on close. No network, no tracking.
struct SurvivalSOSView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var speaker = SpeechSpeaker()
    @StateObject private var travelerStore = TravelerCardStore.shared
    @State private var previousBrightness: CGFloat?
    @State private var activeSpeechKey: String?
    @State private var taxiPlace: Place?
    @ScaledMetric(relativeTo: .headline) private var headerIconSize: CGFloat = 17
    @ScaledMetric(relativeTo: .title3) private var headerTitleSize: CGFloat = 20
    @ScaledMetric(relativeTo: .caption) private var headerHintSize: CGFloat = 12
    @ScaledMetric(relativeTo: .headline) private var doneSize: CGFloat = 16

    private var hospitalPlaces: [Place] {
        EmergencyContacts.compactMap(\.taxiPlace)
    }

    var body: some View {
        ZStack {
            Color(hex: "0F1216").ignoresSafeArea()

            VStack(spacing: 0) {
                header

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 12) {
                        personalTopCards

                        ForEach(SOSPhrase.all) { phrase in
                            VStack(spacing: 8) {
                                SOSPhraseCard(phrase: phrase, activeSpeechKey: activeSpeechKey) { chinese in
                                    speak(phrase, chinese: chinese)
                                }
                                if phrase.id == "hospital" && !hospitalPlaces.isEmpty {
                                    hospitalTaxiStrip
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 10)
                    .padding(.bottom, 16)
                }

                doneBar
            }
        }
        .fullScreenCover(item: $taxiPlace) { place in
            TaxiCardView(place: place)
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
        // Full-screen cover stays mounted while the phone is locked or the app
        // is backgrounded; restore brightness off-screen and back on return.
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

    // MARK: - Header / footer

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(DesignSystem.emergencyRed)
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: headerIconSize, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: 38, height: 38)

            VStack(alignment: .leading, spacing: 1) {
                Text("SOS · 救命卡")
                    .font(.system(size: headerTitleSize, weight: .heavy))
                    .foregroundStyle(.white)
                Text("Show this screen — tap 中文 or English to speak")
                    .font(.system(size: headerHintSize, weight: .medium))
                    .foregroundStyle(.white.opacity(0.65))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }

            Spacer(minLength: 0)

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(.white.opacity(0.14)))
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityLabel("Close SOS card")
            .accessibilityIdentifier("sos.close")
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 8)
    }

    private var doneBar: some View {
        Button {
            dismiss()
        } label: {
            Text("Done · 关闭")
                .font(.system(size: doneSize, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Capsule().stroke(.white.opacity(0.35), lineWidth: 1))
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityIdentifier("sos.done")
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .padding(.bottom, 6)
    }

    // MARK: - Personal cards & hospital taxi shortcuts

    @ViewBuilder
    private var personalTopCards: some View {
        let profile = travelerStore.profile
        if profile.hasCustomAllergy {
            let zh = profile.customAllergyZh.trimmingCharacters(in: .whitespacesAndNewlines)
            let en = profile.customAllergyEn.trimmingCharacters(in: .whitespacesAndNewlines)
            let customPhrase = SOSPhrase(
                id: "personal-allergy",
                chinese: zh.isEmpty ? en : zh,
                english: en.isEmpty ? "Personal medical / allergy note" : en,
                spokenChinese: zh.isEmpty ? en : zh,
                spokenEnglish: en.isEmpty ? zh : en,
                icon: "heart.text.square.fill"
            )
            SOSPhraseCard(phrase: customPhrase, activeSpeechKey: activeSpeechKey) { chinese in
                speak(customPhrase, chinese: chinese)
            }
        }

        if let hotelPlace = profile.hotelTaxiPlace {
            Button {
                Haptic.selection()
                taxiPlace = hotelPlace
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "bed.double.fill")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(DesignSystem.accent))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("BACK TO MY HOTEL · 回酒店打车卡")
                            .font(DesignSystem.Typeface.overline)
                            .tracking(1.1)
                            .foregroundStyle(Color(hex: "5C554E"))
                        Text(hotelPlace.nameZh ?? hotelPlace.name)
                            .font(.headline.weight(.bold))
                            .foregroundStyle(Color(hex: "1E1B18"))
                            .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    Image(systemName: "car.fill")
                        .font(.headline)
                        .foregroundStyle(DesignSystem.accent)
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.white))
            }
            .buttonStyle(PressScaleButtonStyle())
            .accessibilityIdentifier("sos.backToHotel")
        }
    }

    private var hospitalTaxiStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(hospitalPlaces) { hospital in
                    Button {
                        Haptic.selection()
                        taxiPlace = hospital
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "car.fill")
                                .font(.caption.weight(.semibold))
                            Text("Taxi: \(hospital.nameZh ?? hospital.name)")
                                .font(DesignSystem.Typeface.caption.weight(.semibold))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .frame(minHeight: 44)
                        .background(Capsule().fill(DesignSystem.emergencyRed.opacity(0.85)))
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
            }
        }
    }

    // MARK: - Speech

    private func speak(_ phrase: SOSPhrase, chinese: Bool) {
        let key = "\(phrase.id)-\(chinese ? "zh" : "en")"
        activeSpeechKey = key
        Haptic.selection()
        speaker.speak(
            chinese ? phrase.spokenChinese : phrase.spokenEnglish,
            language: chinese ? "zh-CN" : "en-US"
        )
        Task {
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            if activeSpeechKey == key { activeSpeechKey = nil }
        }
    }
}

// MARK: - Card

/// Deliberately fixed black-on-white card regardless of the system scheme:
/// the screen is held up to a stranger under bright light, so contrast must
/// not depend on dark mode.
private struct SOSPhraseCard: View {
    let phrase: SOSPhrase
    let activeSpeechKey: String?
    let onSpeak: (Bool) -> Void

    private let ink = Color(hex: "1E1B18")
    private let inkSecondary = Color(hex: "5C554E")
    private let inactiveFill = Color(hex: "EFEAE1")
    @ScaledMetric(relativeTo: .subheadline) private var cardIconSize: CGFloat = 15
    @ScaledMetric(relativeTo: .caption) private var cardLabelSize: CGFloat = 12
    @ScaledMetric(relativeTo: .largeTitle) private var zhShortSize: CGFloat = 48
    @ScaledMetric(relativeTo: .largeTitle) private var zhLongSize: CGFloat = 36
    @ScaledMetric(relativeTo: .title3) private var englishSize: CGFloat = 23
    @ScaledMetric(relativeTo: .subheadline) private var speakIconSize: CGFloat = 14
    @ScaledMetric(relativeTo: .headline) private var speakTitleSize: CGFloat = 16

    private var zhKey: String { "\(phrase.id)-zh" }
    private var enKey: String { "\(phrase.id)-en" }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: phrase.icon)
                    .font(.system(size: cardIconSize, weight: .bold))
                    .foregroundStyle(DesignSystem.emergencyRed)
                Text(phrase.english.uppercased())
                    .font(.system(size: cardLabelSize, weight: .heavy))
                    .tracking(1.1)
                    .foregroundStyle(inkSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 0)
            }

            Text(phrase.chinese)
                .font(.system(size: phrase.chinese.count > 6 ? zhLongSize : zhShortSize, weight: .heavy))
                .foregroundStyle(ink)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("sos.card.\(phrase.id).zhText")

            Text(phrase.english)
                .font(.system(size: englishSize, weight: .semibold))
                .foregroundStyle(inkSecondary)
                .lineLimit(2)
                .minimumScaleFactor(0.75)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 10) {
                speakButton(title: "中文", key: zhKey, identifier: "sos.card.\(phrase.id).zh") {
                    onSpeak(true)
                }
                speakButton(title: "English", key: enKey, identifier: "sos.card.\(phrase.id).en") {
                    onSpeak(false)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.white)
        )
    }

    private func speakButton(
        title: String,
        key: String,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        let isActive = activeSpeechKey == key
        return Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: isActive ? "speaker.wave.3.fill" : "speaker.wave.2.fill")
                    .font(.system(size: speakIconSize, weight: .bold))
                Text(title)
                    .font(.system(size: speakTitleSize, weight: .bold))
            }
            .foregroundStyle(isActive ? Color.white : ink)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isActive ? DesignSystem.emergencyRed : inactiveFill)
            )
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(title == "中文" ? "Speak Chinese" : "Speak English")
    }
}
