import SwiftUI
import LongownCore

public struct ItemsView: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pendingDelete: OwnedItem?
    @State private var searchText = ""
    @State private var showingSearch = false
    @State private var selectedCategory: ItemCategory? = nil
    @State private var sortOrder: SortOrder = .newest

    public enum Filter: String, Sendable {
        case active
        case archived
        case watchlist
    }

    public enum SortOrder: String, CaseIterable, Sendable, Identifiable {
        case newest
        case lowestCost
        case highestCost
        case nextMilestone

        public var id: String { rawValue }

        var label: String {
            switch self {
            case .newest: return String(localized: "Newest")
            case .lowestCost: return String(localized: "Lowest / day")
            case .highestCost: return String(localized: "Highest / day")
            case .nextMilestone: return String(localized: "Next milestone")
            }
        }
    }

    private let items: [OwnedItem]
    private let summary: OwnershipSummary
    private let filter: Filter
    private let currencyCode: String
    private let photos: [UUID: Data]
    private let onFilter: (Filter) -> Void
    private let onAdd: () -> Void
    private let onCalibrate: (() -> Void)?
    private let onSelect: (OwnedItem) -> Void
    private let onShare: (OwnedItem) -> Void
    private let onDelete: (OwnedItem) -> Void
    private let onConvertWatchlist: ((OwnedItem) -> Void)?
    private let onLoadSamples: () -> Void

    public init(
        items: [OwnedItem],
        summary: OwnershipSummary,
        filter: Filter,
        currencyCode: String,
        photos: [UUID: Data] = [:],
        onFilter: @escaping (Filter) -> Void,
        onAdd: @escaping () -> Void,
        onCalibrate: (() -> Void)? = nil,
        onSelect: @escaping (OwnedItem) -> Void,
        onShare: @escaping (OwnedItem) -> Void = { _ in },
        onDelete: @escaping (OwnedItem) -> Void = { _ in },
        onConvertWatchlist: ((OwnedItem) -> Void)? = nil,
        onLoadSamples: @escaping () -> Void = {}
    ) {
        self.items = items
        self.summary = summary
        self.filter = filter
        self.currencyCode = currencyCode
        self.photos = photos
        self.onFilter = onFilter
        self.onAdd = onAdd
        self.onCalibrate = onCalibrate
        self.onSelect = onSelect
        self.onShare = onShare
        self.onDelete = onDelete
        self.onConvertWatchlist = onConvertWatchlist
        self.onLoadSamples = onLoadSamples
    }

    private var statusFiltered: [OwnedItem] {
        items.filter { item in
            switch filter {
            case .active: return item.status == .active
            case .archived: return item.status == .retired || item.status == .sold
            case .watchlist: return item.status == .considering
            }
        }
    }

    private var availableCategories: [ItemCategory] {
        let present = Set(statusFiltered.map(\.category))
        return ItemCategory.allCases.filter { present.contains($0) }
    }

    private var visible: [OwnedItem] {
        var result = statusFiltered
        if let selectedCategory {
            result = result.filter { $0.category == selectedCategory }
        }
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !query.isEmpty {
            result = result.filter {
                $0.name.localizedCaseInsensitiveContains(query)
                    || ($0.note?.localizedCaseInsensitiveContains(query) ?? false)
                    || ($0.serialNumber?.localizedCaseInsensitiveContains(query) ?? false)
            }
        }
        switch sortOrder {
        case .newest:
            return result.sorted { $0.purchasedAt > $1.purchasedAt }
        case .lowestCost:
            return result.sorted { OwnershipEngine.effectiveCost(of: $0) < OwnershipEngine.effectiveCost(of: $1) }
        case .highestCost:
            return result.sorted { OwnershipEngine.effectiveCost(of: $0) > OwnershipEngine.effectiveCost(of: $1) }
        case .nextMilestone:
            return result.sorted {
                let d0 = MilestoneEngine.progress(for: $0).daysToNext ?? Int.max
                let d1 = MilestoneEngine.progress(for: $1).daysToNext ?? Int.max
                return d0 < d1
            }
        }
    }

    private var watchlistCount: Int {
        items.filter { $0.status == .considering }.count
    }

    private var todayDrop: Double {
        OwnershipEngine.dailyCostDrop(of: items.filter { $0.currencyCode == currencyCode })
    }

    private var otherCurrencyCount: Int {
        items.filter { $0.status == .active && $0.currencyCode != currencyCode }.count
    }

    /// Zero-decimal currencies format 0.4 as "0"; require a visible unit first.
    private var todayDropThreshold: Double {
        CurrencyFormat.usesZeroDecimals(currencyCode) ? 0.5 : 0.005
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                CardSurface {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionTitle(String(localized: "Daily Cost"))
                        CostRateText(
                            rate: summary.dailyBurn,
                            currencyCode: currencyCode,
                            size: 36
                        )
                        if todayDrop >= todayDropThreshold {
                            HStack(spacing: 4) {
                                Image(systemName: "arrow.down.forward")
                                    .font(.caption2.weight(.bold))
                                Text(String(
                                    format: NSLocalizedString("%@ less than yesterday", comment: ""),
                                    CurrencyFormat.string(todayDrop, code: currencyCode)
                                ))
                            }
                            .font(.caption.weight(.medium))
                            .foregroundStyle(theme.accentText)
                            .accessibilityIdentifier("items.todayDrop")
                        }
                        HStack(alignment: .top, spacing: 12) {
                            StatBlock(
                                value: CurrencyFormat.string(summary.totalHeld, code: currencyCode),
                                label: String(localized: "Total Held")
                            )
                            .frame(maxWidth: .infinity, alignment: .leading)
                            StatBlock(
                                value: "\(summary.activeCount)",
                                label: String(localized: "Items Active")
                            )
                            .frame(maxWidth: .infinity, alignment: .leading)
                            StatBlock(
                                value: String(format: "%.0f", summary.avgDaysHeld),
                                label: String(localized: "Avg Days")
                            )
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        if otherCurrencyCount > 0 {
                            Text(String(
                                format: String(localized: "Totals in %@ only. Other currencies are listed per item."),
                                currencyCode
                            ))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("items.currencyNote")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                Picker(String(localized: "Filter"), selection: Binding(
                    get: { filter },
                    set: {
                        selectedCategory = nil
                        onFilter($0)
                    }
                )) {
                    Text(String(localized: "Active")).tag(Filter.active)
                    Text(String(localized: "Archived")).tag(Filter.archived)
                    Text(watchlistCount > 0
                         ? "\(String(localized: "Watchlist")) (\(watchlistCount))"
                         : String(localized: "Watchlist"))
                        .tag(Filter.watchlist)
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("items.filter")

                if !statusFiltered.isEmpty {
                    filterControlsBar
                }

                if visible.isEmpty {
                    CardSurface {
                        VStack(spacing: 8) {
                            if let art = LongownArt.image("lo-empty-shelf") {
                                art
                                    .resizable()
                                    .scaledToFill()
                                    .frame(height: 132)
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            } else {
                                Image(systemName: "tray")
                                    .font(.title)
                                    .foregroundStyle(.secondary)
                            }
                            if filter == .watchlist {
                                Text(String(localized: "Simulate a purchase before buying to track a 7-day cooling-off list."))
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                                if let onCalibrate {
                                    Button(String(localized: "Open Pre-Buy Calibrator")) {
                                        onCalibrate()
                                    }
                                    .font(.subheadline.weight(.medium))
                                    .tint(theme.accentText)
                                }
                            } else {
                                Text(String(localized: "No items yet. Add the first one."))
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                if filter == .active && searchText.isEmpty && selectedCategory == nil {
                                    Button(String(localized: "Load Sample Gear")) {
                                        onLoadSamples()
                                    }
                                    .font(.subheadline.weight(.medium))
                                    .tint(theme.accentText)
                                    .accessibilityIdentifier("items.samples")
                                }
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                    }
                    .accessibilityIdentifier("items.empty")
                } else {
                    LazyVStack(spacing: 10) {
                        ForEach(Array(visible.enumerated()), id: \.element.id) { index, item in
                            Button { onSelect(item) } label: {
                                ItemRow(
                                    item: item,
                                    photoData: photos[item.id]
                                )
                            }
                            .buttonStyle(TactilePressButtonStyle())
                            .contextMenu {
                                if item.status == .considering, let onConvertWatchlist {
                                    Button {
                                        onConvertWatchlist(item)
                                    } label: {
                                        Label(String(localized: "Bought It — Convert to Active"), systemImage: "checkmark.circle")
                                    }
                                }
                                Button {
                                    onShare(item)
                                } label: {
                                    Label(String(localized: "Share card"), systemImage: "square.and.arrow.up")
                                }
                                Button(role: .destructive) {
                                    pendingDelete = item
                                } label: {
                                    Label(String(localized: "Delete"), systemImage: "trash")
                                }
                            }
                            .accessibilityIdentifier("item.row.\(item.id.uuidString)")
                            // Active/Archived 切换时 0.03s 错落 + 8pt 微位移进场。
                            .transition(.opacity.combined(with: .offset(y: 8)))
                            .animation(
                                reduceMotion || AmbientMotion.isUITesting
                                    ? nil
                                    : .easeOut(duration: 0.25).delay(Double(index) * 0.03),
                                value: filter
                            )
                        }
                    }
                }
            }
            .padding()
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .confirmationDialog(
            String(localized: "Delete this item?"),
            isPresented: Binding(
                get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } }
            ),
            titleVisibility: .visible,
            presenting: pendingDelete
        ) { item in
            Button(String(localized: "Delete"), role: .destructive) {
                pendingDelete = nil
                onDelete(item)
            }
            Button(String(localized: "Cancel"), role: .cancel) {
                pendingDelete = nil
            }
        }
        .background(theme.background.ignoresSafeArea())
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if let onCalibrate {
                    Button { onCalibrate() } label: {
                        Label(String(localized: "Calibrate"), systemImage: "gauge.with.dots.needle.33percent")
                    }
                    .accessibilityIdentifier("items.calibrate")
                }
                Button { onAdd() } label: {
                    Label(String(localized: "Add Item"), systemImage: "plus")
                }
                .accessibilityIdentifier("items.add")
            }
        }
        #if os(iOS)
        .toolbarBackground(theme.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        #endif
    }

    private var filterControlsBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Button {
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) {
                        showingSearch.toggle()
                        if !showingSearch { searchText = "" }
                    }
                } label: {
                    Label(
                        searchText.isEmpty ? String(localized: "Search") : searchText,
                        systemImage: "magnifyingglass"
                    )
                    .font(.caption.weight(.medium))
                    .foregroundStyle(showingSearch || !searchText.isEmpty ? theme.accentText : .secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(theme.foreground.opacity(0.06), in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("items.searchToggle")

                Menu {
                    ForEach(SortOrder.allCases) { option in
                        Button {
                            sortOrder = option
                        } label: {
                            if sortOrder == option {
                                Label(option.label, systemImage: "checkmark")
                            } else {
                                Text(option.label)
                            }
                        }
                    }
                } label: {
                    Label(sortOrder.label, systemImage: "arrow.up.arrow.down")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(theme.foreground.opacity(0.06), in: Capsule())
                }
                .accessibilityIdentifier("items.sort")

                Spacer(minLength: 0)
            }

            if showingSearch {
                TextField(String(localized: "Search name, note, or serial"), text: $searchText)
                    .font(.subheadline)
                    #if os(iOS)
                    .textFieldStyle(.roundedBorder)
                    #endif
                    .accessibilityIdentifier("items.searchField")
            }

            if availableCategories.count > 1 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        categoryChip(title: String(localized: "All"), active: selectedCategory == nil) {
                            selectedCategory = nil
                        }
                        ForEach(availableCategories, id: \.self) { category in
                            categoryChip(
                                title: category.rawValue.capitalized,
                                active: selectedCategory == category
                            ) {
                                selectedCategory = selectedCategory == category ? nil : category
                            }
                        }
                    }
                }
            }
        }
    }

    private func categoryChip(title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(active ? theme.buttonText : .secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    Capsule().fill(active ? theme.accent : theme.foreground.opacity(0.06))
                )
        }
        .buttonStyle(.plain)
    }
}

private struct ItemRow: View {
    @Environment(\.theme) private var theme

    let item: OwnedItem
    private var currencyCode: String { item.currencyCode }
    let photoData: Data?

    private var days: Int {
        OwnershipEngine.daysHeld(of: item)
    }

    private var daily: Double {
        OwnershipEngine.effectiveCost(of: item)
    }

    /// 向下一里程碑的推进比例（与详情页同一算法）。
    private var milestoneFraction: Double {
        let milestone = MilestoneEngine.progress(for: item)
        guard let next = milestone.nextThreshold, next > 0 else { return 1 }
        return min(1, max(0, next / max(daily, next)))
    }

    var body: some View {
        CardSurface {
            HStack(spacing: 12) {
                ItemThumb(
                    data: photoData,
                    name: item.name,
                    accent: theme.accent,
                    artworkName: "lo-cat-\(item.category.rawValue)",
                    textColor: theme.accentText
                )
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(item.name)
                            .font(.headline)
                            .lineLimit(1)
                        if item.id == SampleCatalog.proItemID {
                            Text(String(localized: "Sample · Pro"))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(theme.accentText)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(theme.accent.opacity(0.18), in: Capsule())
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                    }
                    if item.status == .considering {
                        let untilText = item.coolingOffUntil?.formatted(date: .abbreviated, time: .omitted) ?? ""
                        Text(untilText.isEmpty
                             ? CurrencyFormat.string(item.price, code: currencyCode)
                             : "\(CurrencyFormat.string(item.price, code: currencyCode)) · \(untilText)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    } else if item.trackingMode == .perUse {
                        Text(String(format: NSLocalizedString("%lld uses · %@", comment: ""), max(1, item.usageCount), CurrencyFormat.string(item.price, code: currencyCode)))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    } else {
                        Text(String(format: NSLocalizedString("%lld days · %@", comment: ""), days, CurrencyFormat.string(item.price, code: currencyCode)))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }
                Spacer(minLength: 4)
                HStack(spacing: 6) {
                    MilestoneMiniRing(
                        progress: milestoneFraction,
                        underOneDollar: daily < CurrencyFormat.milestoneScale(item.currencyCode),
                        accent: theme.accent
                    )
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(CurrencyFormat.string(daily, code: currencyCode))
                            .font(.title3.weight(.semibold))
                            .monospacedDigit()
                            .contentTransition(.numericText(countsDown: true))
                        Text("/ \(item.trackingMode == .perUse ? String(localized: "use") : String(localized: "day"))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
