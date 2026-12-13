import SwiftUI

struct WuhanEvent: Identifiable, Codable {
    let id: String
    let month: Int
    let name: String
    let description: String
    let category: String
    let dateInfo: String
}

let WuhanEvents: [WuhanEvent] = [
    WuhanEvent(id: "ny", month: 1, name: "New Year's Day", description: "City-wide celebrations, fireworks displays along the Yangtze River, and special events at major squares.", category: "Festival", dateInfo: "January 1"),
    WuhanEvent(id: "cny", month: 1, name: "Chinese New Year (Spring Festival)", description: "The most important Chinese holiday. Visit temple fairs, watch dragon dances, and enjoy festive street food. Many shops may close during this period.", category: "Festival", dateInfo: "Late Jan - Mid Feb (varies)"),
    WuhanEvent(id: "lantern", month: 2, name: "Lantern Festival", description: "Colorful lantern displays across the city, especially at Yellow Crane Tower and East Lake. Solve lantern riddles and eat tangyuan (sweet rice balls).", category: "Festival", dateInfo: "15th day of Lunar New Year"),
    WuhanEvent(id: "cherry", month: 3, name: "Cherry Blossom Season", description: "Wuhan's famous cherry blossoms bloom at Wuhan University and East Lake Cherry Blossom Park. The city's most photographed season.", category: "Nature", dateInfo: "Mid March - Early April"),
    WuhanEvent(id: "peach", month: 4, name: "Peach Blossom Festival", description: "Thousands of peach trees bloom in the outskirts of Wuhan. Perfect for photography and outdoor picnics.", category: "Nature", dateInfo: "Early - Mid April"),
    WuhanEvent(id: "qingming", month: 4, name: "Qingming Festival", description: "A traditional tomb-sweeping festival. Also a good time for spring outings to parks and historical sites.", category: "Cultural", dateInfo: "April 4-5"),
    WuhanEvent(id: "labour", month: 5, name: "Labour Day Golden Week", description: "A major travel period. Wuhan is lively with events, but attractions can be crowded. Book accommodations in advance.", category: "Holiday", dateInfo: "May 1-5"),
    WuhanEvent(id: "dragonboat", month: 6, name: "Dragon Boat Festival", description: "Watch dragon boat races on East Lake, enjoy zongzi (sticky rice dumplings), and experience traditional Chinese culture.", category: "Festival", dateInfo: "June (varies)"),
    WuhanEvent(id: "crossriver", month: 7, name: "Wuhan Cross-Yangtze Swim", description: "An annual swimming event across the Yangtze River. Thousands of participants make this thrilling spectacle.", category: "Sports", dateInfo: "July 16"),
    WuhanEvent(id: "summer", month: 7, name: "Summer Music Festival", description: "Outdoor concerts and music events across the city, featuring both Chinese and international artists.", category: "Entertainment", dateInfo: "July - August"),
    WuhanEvent(id: "nationalday", month: 10, name: "National Day Golden Week", description: "China's National Day celebration. Fireworks, flag-raising ceremony, and special events across the city.", category: "Holiday", dateInfo: "October 1-7"),
    WuhanEvent(id: "midautumn", month: 9, name: "Mid-Autumn Festival", description: "Moon-gazing at Yellow Crane Tower, eating mooncakes, and enjoying the full moon over the Yangtze River.", category: "Cultural", dateInfo: "September (varies)"),
    WuhanEvent(id: "marathon", month: 10, name: "Wuhan Marathon", description: "An international marathon event running through the city's iconic landmarks, including the Yangtze River Bridge.", category: "Sports", dateInfo: "October"),
    WuhanEvent(id: "winterscape", month: 12, name: "Winter Scenery at East Lake", description: "Mist-covered East Lake in winter creates a poetic landscape. Fewer tourists, peaceful atmosphere, excellent photography.", category: "Nature", dateInfo: "December - February"),
    WuhanEvent(id: "xmas", month: 12, name: "Christmas Celebrations", description: "While not a public holiday, many shopping malls and hotels have festive decorations. International bars and restaurants host Christmas events.", category: "Entertainment", dateInfo: "December 24-25"),
]

struct EventsCalendarView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.md) {
            DesignSystem.sectionLabel("Events Calendar")

            Text("Major events, festivals, and seasonal attractions in Wuhan throughout the year.")
                .font(DesignSystem.Typeface.caption)
                .foregroundStyle(DesignSystem.textSecondary)

            ForEach(groupedByMonth(), id: \.month) { group in
                monthSection(group.month, events: group.events)
            }
        }
    }

    private func monthSection(_ month: Int, events: [WuhanEvent]) -> some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.xs) {
            Text(monthName(month))
                .font(DesignSystem.Typeface.headline.weight(.semibold))
                .foregroundStyle(DesignSystem.accent)
                .padding(.top, DesignSystem.Space.xs)

            ForEach(events) { event in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(event.name)
                            .font(DesignSystem.Typeface.subheadline.weight(.medium))
                            .foregroundStyle(DesignSystem.textPrimary)
                        Spacer()
                        Text(event.category)
                            .font(DesignSystem.Typeface.caption2)
                            .foregroundStyle(DesignSystem.warmAmber)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(DesignSystem.warmAmber.opacity(0.15))
                            .clipShape(Capsule())
                    }
                    Text(event.description)
                        .font(DesignSystem.Typeface.caption)
                        .foregroundStyle(DesignSystem.textSecondary)
                        .lineLimit(3)
                    Text(event.dateInfo)
                        .font(DesignSystem.Typeface.caption2)
                        .foregroundStyle(DesignSystem.textTertiary)
                }
                .padding(.vertical, 6)
                .padding(.horizontal, DesignSystem.Space.sm)
                .background(DesignSystem.surfaceMuted)
                .clipShape(RoundedRectangle(cornerRadius: DesignSystem.Radius.sm, style: .continuous))
            }
        }
    }

    private func groupedByMonth() -> [(month: Int, events: [WuhanEvent])] {
        let grouped = Dictionary(grouping: WuhanEvents) { $0.month }
        return grouped.map { ($0.key, $0.value.sorted { $0.name < $1.name }) }
            .sorted { $0.month < $1.month }
    }

    private func monthName(_ month: Int) -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "MMMM"
        if let date = Calendar.current.date(from: DateComponents(month: month)) {
            return dateFormatter.string(from: date)
        }
        return ""
    }
}