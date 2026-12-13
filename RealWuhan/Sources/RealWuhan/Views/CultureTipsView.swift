import SwiftUI

struct CultureTip: Identifiable, Codable {
    let id: String
    let title: String
    let category: String
    let tips: [String]
}

let CultureTips: [CultureTip] = [
    CultureTip(id: "greetings", title: "Greetings & Introductions", category: "Social Etiquette", tips: [
        "A handshake is the standard greeting. A slight nod shows respect.",
        "Use formal titles (Mr./Ms. + surname) until invited to use first names.",
        "Chinese people often ask 'Have you eaten?' (你吃了吗?) as a greeting — it's not an invitation to eat, just a friendly hello.",
        "Avoid hugging or kissing on the cheek as a first greeting.",
        "When meeting someone older or more senior, let them initiate the handshake.",
    ]),
    CultureTip(id: "savingface", title: "The Concept of 'Face'", category: "Social Etiquette", tips: [
        "'Face' (面子, miànzi) represents social reputation and dignity. Avoid causing someone to 'lose face' by criticizing them in public.",
        "Praise in public, correct in private.",
        "If someone politely declines an offer, don't insist too many times — it may be a 'face-saving' gesture.",
        "Giving face can mean showing respect, offering praise, or accepting an invitation graciously.",
        "Avoid direct confrontation or heated arguments in public settings.",
    ]),
    CultureTip(id: "dining", title: "Dining Etiquette", category: "Food & Dining", tips: [
        "Wait for the host to invite you to start eating before you begin.",
        "Never stick chopsticks upright in a bowl of rice — it resembles incense sticks used at funerals.",
        "Don't point at people with chopsticks.",
        "It's polite to try a bit of every dish offered to you.",
        "If you don't want to drink alcohol, say 'I'm allergic' or 'I'm taking medicine' — it's a socially acceptable excuse.",
        "When pouring tea, pour for others first, then yourself.",
        "Tapping the table with two fingers is a traditional way to say 'thank you' when someone pours tea.",
    ]),
    CultureTip(id: "giftgiving", title: "Gift Giving", category: "Customs", tips: [
        "Gifts are appreciated but often politely refused once or twice before acceptance — this is normal.",
        "Avoid giving clocks (送钟, sòngzhōng) — the phrase sounds like 'attending a funeral'.",
        "Avoid giving pears (梨, lí) — it sounds like 'separation' (离, lí).",
        "Avoid giving white flowers or anything in sets of four (the number sounds like 'death').",
        "Red envelopes (红包, hóngbāo) with money are appropriate for weddings and Chinese New Year.",
        "Gifts are typically not opened in front of the giver.",
    ]),
    CultureTip(id: "bargaining", title: "Bargaining", category: "Shopping", tips: [
        "Bargaining is expected at markets and street stalls, but not in department stores or malls.",
        "Start by offering about 30-50% of the asking price, then negotiate up.",
        "Keep it friendly and lighthearted — smile while bargaining.",
        "If you're not interested, simply say 'Too expensive, thank you' (太贵了,谢谢) and walk away politely.",
        "Don't bargain if you have no intention of buying.",
    ]),
    CultureTip(id: "photography", title: "Photography", category: "Travel Tips", tips: [
        "Always ask permission before taking photos of people, especially in rural areas or of ethnic minorities.",
        "Some temples and museums prohibit photography — look for signs.",
        "It's illegal to take photos of military installations, government buildings, and certain bridges.",
        "Drone photography requires special permits in urban areas.",
    ]),
    CultureTip(id: "transport", title: "Public Transport Etiquette", category: "Travel Tips", tips: [
        "Queue orderly for the subway and bus — pushing is considered rude.",
        "Give up your seat to elderly, pregnant, or disabled passengers.",
        "Eating or drinking is not allowed on the subway.",
        "Keep your voice down when on public transport.",
        "Stand on the right side of escalators, walk on the left.",
    ]),
    CultureTip(id: "numbers", title: "Lucky & Unlucky Numbers", category: "Customs", tips: [
        "6 (六, liù) — associated with smoothness and good luck.",
        "8 (八, bā) — the luckiest number, sounds like 'prosperity' (发, fā).",
        "9 (九, jiǔ) — associated with longevity and eternity.",
        "4 (四, sì) — unlucky, sounds like 'death' (死, sǐ). Many buildings skip floor 4.",
        "Phone numbers and license plates with many 8s are considered very desirable.",
        "When giving gifts of money, use even numbers (especially 8, 88, 888).",
    ]),
    CultureTip(id: "smoking", title: "Smoking & Vaping", category: "Practical Tips", tips: [
        "Smoking is banned in most indoor public places including restaurants, malls, and hospitals.",
        "Many hotels have non-smoking floors. Request one when booking.",
        "Vaping is less common and may attract attention — check local rules.",
        "If you smoke, always ask those around you if they mind.",
    ]),
    CultureTip(id: "language", title: "Language & Communication", category: "Practical Tips", tips: [
        "English is not widely spoken outside of hotels and tourist areas.",
        "Learn a few key phrases: 你好 (Hello), 谢谢 (Thank you), 多少钱 (How much?), 厕所 (Toilet).",
        "Having a translation app on your phone is essential.",
        "WeChat's built-in translation feature is very useful for menus and signs.",
        "Many signs in major cities are bilingual (Chinese + English), but smaller places may not be.",
    ]),
]

struct CultureTipsView: View {
    @State private var expandedCategory: String?

    var body: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.md) {
            DesignSystem.sectionLabel("Cultural Tips")

            Text("Understanding Chinese customs and etiquette will make your trip to Wuhan smoother and more enjoyable.")
                .font(DesignSystem.Typeface.caption)
                .foregroundStyle(DesignSystem.textSecondary)

            ForEach(groupedByCategory(), id: \.category) { group in
                categorySection(category: group.category, tips: group.tips)
            }
        }
    }

    private func groupedByCategory() -> [(category: String, tips: [CultureTip])] {
        let grouped = Dictionary(grouping: CultureTips) { $0.category }
        return grouped.map { ($0.key, $0.value) }
            .sorted { $0.category < $1.category }
    }

    @ViewBuilder
    private func categorySection(category: String, tips: [CultureTip]) -> some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.xs) {
            Text(category)
                .font(DesignSystem.Typeface.headline.weight(.semibold))
                .foregroundStyle(DesignSystem.accent)
                .padding(.top, DesignSystem.Space.xs)

            ForEach(tips) { tip in
                DisclosureGroup {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(tip.tips, id: \.self) { detail in
                            HStack(alignment: .top, spacing: DesignSystem.Space.sm) {
                                Text("•")
                                    .foregroundStyle(DesignSystem.accent)
                                Text(detail)
                                    .font(DesignSystem.Typeface.caption)
                                    .foregroundStyle(DesignSystem.textSecondary)
                            }
                        }
                    }
                    .padding(.leading, 4)
                    .padding(.bottom, 8)
                } label: {
                    Text(tip.title)
                        .font(DesignSystem.Typeface.subheadline.weight(.medium))
                        .foregroundStyle(DesignSystem.textPrimary)
                }
                .tint(DesignSystem.accent)
                .padding(.vertical, 4)
                .padding(.horizontal, DesignSystem.Space.sm)
                .background(DesignSystem.surfaceMuted)
                .clipShape(RoundedRectangle(cornerRadius: DesignSystem.Radius.sm, style: .continuous))
            }
        }
    }
}