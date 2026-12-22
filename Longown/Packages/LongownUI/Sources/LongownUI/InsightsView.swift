import SwiftUI
import LongownCore

public struct InsightsView: View {
    @Environment(\.theme) private var theme

    private let items: [OwnedItem]
    private let summary: OwnershipSummary
    private let currencyCode: String
    private let onShare: () -> Void

    public init(items: [OwnedItem], summary: OwnershipSummary, currencyCode: String, onShare: @escaping () -> Void = {}) {
        self.items = items
        self.summary = summary
        self.currencyCode = currencyCode
        self.onShare = onShare
    }

    private var byCategory: [(ItemCategory, Int)] {
        let groups = Dictionary(grouping: items.filter { $0.status == .active }) { $0.category }
        return groups.map { ($0.key, $0.value.count) }
            .sorted { $0.1 > $1.1 }
    }

    private var archivedCount: Int { items.filter { $0.status != .active }.count }

    private var otherCurrencyActiveCount: Int {
        items.filter { $0.status == .active && $0.currencyCode != currencyCode }.count
    }

    private var recoveredValue: Double {
        items.filter { $0.status == .sold && $0.currencyCode == currencyCode }
            .reduce(0) { $0 + max(0, $1.soldPrice ?? 0) }
    }

    private var milestoneWall: [OwnedItem] {
        items.filter { MilestoneEngine.progress(for: $0).reachedThresholds.count >= 3 }
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                CardSurface {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionTitle(String(localized: "Daily Burn"))
                        CostRateText(rate: summary.dailyBurn, currencyCode: currencyCode)
                        Text(String(format: NSLocalizedString("%lld active items", comment: ""), summary.activeCount))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if otherCurrencyActiveCount > 0 {
                            Text(String(
                                format: String(localized: "Totals in %@ only. Other currencies are listed per item."),
                                currencyCode
                            ))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("insights.currencyNote")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                CardSurface {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionTitle(String(localized: "By Category"))
                        if byCategory.isEmpty {
                            Text(String(localized: "No active items"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            let maxCount = byCategory.first?.1 ?? 1
                            ForEach(byCategory, id: \.0) { category, count in
                                ProgressBar(
                                    progress: Double(count) / Double(max(maxCount, 1)),
                                    label: String(format: NSLocalizedString("%@ · %lld", comment: ""), category.rawValue.capitalized, count)
                                )
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                CardSurface {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionTitle(String(localized: "Archived"))
                        StatBlock(
                            value: "\(archivedCount)",
                            label: String(localized: "Items Archived")
                        )
                        StatBlock(
                            value: CurrencyFormat.string(recoveredValue, code: currencyCode),
                            label: String(localized: "Recovered by Selling")
                        )
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                if !milestoneWall.isEmpty {
                    CardSurface {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionTitle(String(localized: "Milestone Wall"))
                            ForEach(milestoneWall) { item in
                                HStack {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(theme.accentText)
                                    Text(item.name).lineLimit(1)
                                    Spacer()
                                    Text("\(OwnershipEngine.daysHeld(of: item)) \(String(localized: "days"))")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .monospacedDigit()
                                }
                                .font(.subheadline)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .padding()
        }
        .background(theme.background.ignoresSafeArea())
        .toolbar {
            Button { onShare() } label: {
                Label(String(localized: "Share collection"), systemImage: "square.and.arrow.up")
            }
            .accessibilityIdentifier("insights.share")
        }
    }
}
