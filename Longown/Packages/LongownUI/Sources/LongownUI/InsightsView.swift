import SwiftUI
import LongownCore

public struct InsightsView: View {
    @Environment(\.theme) private var theme
    @State private var breakdownMetric: BreakdownMetric = .count
    @State private var hideBundleTotals = false

    public enum BreakdownMetric: String, CaseIterable, Sendable, Identifiable {
        case count
        case spend
        case dailyBurn

        public var id: String { rawValue }
    }

    private let items: [OwnedItem]
    private let summary: OwnershipSummary
    private let currencyCode: String
    private let onShare: () -> Void
    private let onSelect: ((OwnedItem) -> Void)?

    public init(
        items: [OwnedItem],
        summary: OwnershipSummary,
        currencyCode: String,
        onShare: @escaping () -> Void = {},
        onSelect: ((OwnedItem) -> Void)? = nil
    ) {
        self.items = items
        self.summary = summary
        self.currencyCode = currencyCode
        self.onShare = onShare
        self.onSelect = onSelect
    }

    private var realActive: [OwnedItem] {
        items.filter { $0.status == .active && $0.id != SampleCatalog.proItemID }
    }

    private var byCategory: [(ItemCategory, Double, String)] {
        let base: [OwnedItem]
        switch breakdownMetric {
        case .count:
            base = realActive
        case .spend:
            base = realActive.filter { $0.currencyCode == currencyCode }
        case .dailyBurn:
            base = realActive.filter { $0.currencyCode == currencyCode && $0.trackingMode == .perDay }
        }
        let groups = Dictionary(grouping: base) { $0.category }
        return groups.map { category, list in
            switch breakdownMetric {
            case .count:
                return (category, Double(list.count), String(format: NSLocalizedString("%@ · %lld", comment: ""), category.rawValue.capitalized, list.count))
            case .spend:
                let total = list.reduce(0.0) { $0 + OwnershipEngine.netCost(of: $1) }
                return (category, total, "\(category.rawValue.capitalized) · \(CurrencyFormat.string(total, code: currencyCode))")
            case .dailyBurn:
                let burn = list.reduce(0.0) { $0 + OwnershipEngine.dailyCost(of: $1) }
                return (category, burn, "\(category.rawValue.capitalized) · \(CurrencyFormat.string(burn, code: currencyCode))/\(String(localized: "day"))")
            }
        }
        .sorted { $0.1 > $1.1 }
    }

    private var archivedCount: Int {
        items.filter { $0.status == .retired || $0.status == .sold }.count
    }

    private var otherCurrencyActiveCount: Int {
        realActive.filter { $0.currencyCode != currencyCode }.count
    }

    private var recoveredValue: Double {
        items.filter { $0.status == .sold && $0.currencyCode == currencyCode }
            .reduce(0) { $0 + max(0, $1.soldPrice ?? 0) }
    }

    private var milestoneWall: [OwnedItem] {
        items.filter {
            $0.id != SampleCatalog.proItemID
                && $0.status != .considering
                && MilestoneEngine.progress(for: $0).reachedThresholds.count >= 3
        }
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
                        HStack {
                            SectionTitle(String(localized: "By Category"))
                            Spacer()
                            Picker(String(localized: "Metric"), selection: $breakdownMetric) {
                                Text(String(localized: "Count")).tag(BreakdownMetric.count)
                                Text(String(localized: "Spend")).tag(BreakdownMetric.spend)
                                Text(String(localized: "Daily")).tag(BreakdownMetric.dailyBurn)
                            }
                            .pickerStyle(.segmented)
                            .frame(maxWidth: 190)
                        }
                        if byCategory.isEmpty {
                            Text(String(localized: "No active items"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            let maxVal = byCategory.first?.1 ?? 1
                            ForEach(byCategory, id: \.0) { _, value, label in
                                ProgressBar(
                                    progress: value / max(maxVal, 1e-9),
                                    label: label
                                )
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                CardSurface {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionTitle(String(localized: "Collection Daily Cost"))
                        let bundles = CategoryBundleEngine.bundles(of: items, currencyCode: currencyCode)
                        if bundles.isEmpty {
                            Text(String(localized: "No active items"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(bundles) { bundle in
                                HStack(alignment: .firstTextBaseline) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(bundle.category.rawValue.capitalized)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(theme.foreground)
                                        Text(String(
                                            format: NSLocalizedString("%lld items in this setup", comment: ""),
                                            bundle.itemCount
                                        ))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    VStack(alignment: .trailing, spacing: 2) {
                                        Text("\(CurrencyFormat.string(bundle.dailyBurn, code: currencyCode))/\(String(localized: "day"))")
                                            .font(.subheadline.weight(.semibold))
                                            .monospacedDigit()
                                            .foregroundStyle(theme.accentText)
                                        if !hideBundleTotals {
                                            Text(CurrencyFormat.string(bundle.totalSpend, code: currencyCode))
                                                .font(.caption)
                                                .monospacedDigit()
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                }
                                .accessibilityIdentifier("insights.bundle.\(bundle.category.rawValue)")
                                if bundle.id != bundles.last?.id {
                                    Divider().opacity(0.25)
                                }
                            }
                        }
                        Toggle(String(localized: "Hide total price"), isOn: $hideBundleTotals)
                            .font(.caption)
                            .tint(theme.accent)
                            .accessibilityIdentifier("insights.hideBundleTotals")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityIdentifier("insights.categoryBundles")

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
                                Button {
                                    onSelect?(item)
                                } label: {
                                    HStack {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(theme.accentText)
                                        Text(item.name)
                                            .foregroundStyle(theme.foreground)
                                            .lineLimit(1)
                                        Spacer()
                                        Text("\(OwnershipEngine.daysHeld(of: item)) \(String(localized: "days"))")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .monospacedDigit()
                                        if onSelect != nil {
                                            Image(systemName: "chevron.right")
                                                .font(.caption2.weight(.semibold))
                                                .foregroundStyle(.tertiary)
                                        }
                                    }
                                    .font(.subheadline)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .disabled(onSelect == nil)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .padding()
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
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
