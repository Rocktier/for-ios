import SwiftUI
import ImageIO
#if canImport(UIKit)
import UIKit
#endif
import LongownCore

public struct ItemDetailView: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @ScaledMetric(relativeTo: .largeTitle) private var heroIconSize: CGFloat = 54

    private let item: OwnedItem
    private var currencyCode: String { item.currencyCode }
    private let photoData: Data?
    private let receiptPhotoData: Data?
    private let onRetire: () -> Void
    private let onSold: () -> Void
    private let onDelete: () -> Void
    private let onRestore: () -> Void
    private let onEdit: () -> Void
    private let onShare: (ShareTemplate) -> Void
    private let onAddUse: () -> Void
    private let onClose: (() -> Void)?
    private let comparisonItem: OwnedItem?
    /// Shares the net-after-resale poster using the current simulator value.
    private let onShareResale: ((Double) -> Void)?
    private let onAddEvent: (ItemLedgerEvent) -> Void
    private let onDeleteEvent: (UUID) -> Void
    /// `(hidePurchasePrice, maskSerialNumber)` -> 导出单品二手溯源履历 PDF
    private let onExportProvenance: ((Bool, Bool) -> Void)?
    private let onConvertToActive: (() -> Void)?
    private let highlightedMilestoneBadge: String?

    @State private var feedbackTick = 0
    @State private var simulatedResale = 0.0
    @State private var pendingConfirmation: Confirmation?
    /// 次要明细默认收起：这一屏原本叠到 8 张 CardSurface，回本进度反而被挤出首屏。
    @State private var detailsExpanded = false
    @State private var showingAddEvent = false
    @State private var showingProvenanceOptions = false
    @State private var dossierHidePrice = true
    @State private var dossierMaskSerial = false

    public init(
        item: OwnedItem,
        photoData: Data? = nil,
        receiptPhotoData: Data? = nil,
        onRetire: @escaping () -> Void,
        onSold: @escaping () -> Void,
        onEdit: @escaping () -> Void,
        onDelete: @escaping () -> Void = {},
        onRestore: @escaping () -> Void = {},
        onShare: @escaping (ShareTemplate) -> Void,
        onAddUse: @escaping () -> Void,
        onClose: (() -> Void)? = nil,
        comparisonItem: OwnedItem? = nil,
        onShareResale: ((Double) -> Void)? = nil,
        onAddEvent: @escaping (ItemLedgerEvent) -> Void = { _ in },
        onDeleteEvent: @escaping (UUID) -> Void = { _ in },
        onExportProvenance: ((Bool, Bool) -> Void)? = nil,
        onConvertToActive: (() -> Void)? = nil,
        highlightedMilestoneBadge: String? = nil
    ) {
        self.item = item
        self.photoData = photoData
        self.receiptPhotoData = receiptPhotoData
        self.onRetire = onRetire
        self.onSold = onSold
        self.onEdit = onEdit
        self.onDelete = onDelete
        self.onRestore = onRestore
        self.onShare = onShare
        self.onAddUse = onAddUse
        self.onClose = onClose
        self.comparisonItem = comparisonItem
        self.onShareResale = onShareResale
        self.onAddEvent = onAddEvent
        self.onDeleteEvent = onDeleteEvent
        self.onExportProvenance = onExportProvenance
        self.onConvertToActive = onConvertToActive
        self.highlightedMilestoneBadge = highlightedMilestoneBadge
    }

    private var days: Int { OwnershipEngine.daysHeld(of: item) }
    private var rate: Double { OwnershipEngine.effectiveCost(of: item) }
    private var milestone: MilestoneProgress { MilestoneEngine.progress(for: item) }
    private var warranty: WarrantyInfo { WarrantyEngine.info(for: item) }

    private var milestoneFraction: Double {
        guard let next = milestone.nextThreshold, next > 0 else { return 1 }
        return min(1, max(0, next / max(rate, next)))
    }

    private enum Confirmation: Identifiable {
        case delete
        case retire

        var id: Int { hashValue }
    }

    private var unitLabel: String {
        item.trackingMode == .perUse ? String(localized: "use") : String(localized: "day")
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                hero

                if let badge = highlightedMilestoneBadge {
                    CardSurface {
                        HStack(spacing: 12) {
                            Image(systemName: "seal.fill")
                                .font(.title2)
                                .foregroundStyle(theme.accentText)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(String(localized: "Milestone Reached"))
                                    .font(.caption.weight(.bold))
                                    .tracking(1.1)
                                    .foregroundStyle(theme.accentText)
                                Text("\(item.name) · \(badge) · Day \(days)")
                                    .font(.subheadline.weight(.semibold))
                                    .monospacedDigit()
                            }
                            Spacer()
                            Button(String(localized: "Pass")) {
                                onShare(.milestonePass)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(theme.accent)
                            .foregroundStyle(theme.buttonText)
                            .controlSize(.small)
                        }
                    }
                    .accessibilityIdentifier("detail.milestoneBanner")
                }

                if item.status == .considering {
                    CardSurface {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionTitle(String(localized: "7-Day Watchlist"))
                            if let until = item.coolingOffUntil {
                                Text(String(
                                    format: NSLocalizedString("Cooling-off review on %@", comment: ""),
                                    until.formatted(date: .abbreviated, time: .omitted)
                                ))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }
                            if let onConvertToActive {
                                Button {
                                    onConvertToActive()
                                } label: {
                                    Label(String(localized: "Bought It — Convert to Active"), systemImage: "checkmark.circle.fill")
                                        .frame(maxWidth: .infinity, minHeight: 44)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(theme.accent)
                                .foregroundStyle(theme.buttonText)
                                .accessibilityIdentifier("detail.convertActive")
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }

                CardSurface {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 12) {
                            StatBlock(
                                value: "\(days)",
                                label: String(localized: "Days Held")
                            )
                            StatBlock(
                                value: CurrencyFormat.string(OwnershipEngine.netCost(of: item), code: item.currencyCode),
                                label: String(localized: "Net Cost")
                            )
                        }
                        if item.trackingMode == .perDay {
                            Divider().opacity(0.3)
                            VStack(alignment: .leading, spacing: 2) {
                                SectionTitle(String(localized: "Coffee Equivalent"))
                                Text(CoffeeEquivalent.text(dailyCost: rate, currencyCode: currencyCode))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(theme.foreground)
                                    .monospacedDigit()
                                Text(String(
                                    format: String(localized: "Estimate · %@ per cup"),
                                    CurrencyFormat.string(CoffeeEquivalent.cupPrice(currencyCode: currencyCode), code: currencyCode)
                                ))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }
                            .accessibilityIdentifier("detail.coffeeEquivalent")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                if item.trackingMode == .perDay {
                    CardSurface {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionTitle(String(localized: "Cost Decay"))
                            CostDecayChart(item: item, currencyCode: item.currencyCode)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }

                CardSurface {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionTitle(String(localized: "Milestone"))
                        MilestoneLadder(progress: milestone, currencyCode: item.currencyCode)
                        Text(milestoneLabel)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        // reachedThresholds 为降序（如 [100, 50, ..., 1]），`.last` 才是已达成的最低门槛。
                        if let reached = milestone.reachedThresholds.last {
                            HStack {
                                Text(String(format: NSLocalizedString("Already below %@ / day", comment: ""), CurrencyFormat.string(reached, code: currencyCode)))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Spacer(minLength: 4)
                                Button {
                                    onShare(.milestonePass)
                                } label: {
                                    Label(String(localized: "Milestone Pass"), systemImage: "seal")
                                        .font(.caption.weight(.semibold))
                                }
                                .buttonStyle(.plain)
                                .foregroundStyle(theme.accentText)
                                .accessibilityIdentifier("detail.milestonePass")
                            }
                        }
                        // 超越另一件物品本来就是里程碑进度的一句话结论，单独占一张
                        // CardSurface 只是让这一屏再多一块同色方块。
                        if let comparisonItem {
                            HStack(alignment: .center, spacing: 8) {
                                Image(systemName: "chart.line.downtrend.xyaxis")
                                    .font(.caption)
                                    .foregroundStyle(theme.accentText)
                                Text(String(
                                    format: NSLocalizedString("Now costs less per day than %@", comment: ""),
                                    comparisonItem.name
                                ))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }
                        }
                        if item.trackingMode == .perDay {
                            Divider().opacity(0.3)
                            returnCountdownContent
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                serviceLogCard

                // 保修、序列号、转卖模拟与履历书导出收进一张折叠卡，保持首屏紧凑。
                if item.status == .active && item.price > 0
                    || warranty.status != .none
                    || !(item.serialNumber?.isEmpty ?? true)
                    || item.maintenanceIntervalDays != nil
                    || receiptPhotoData != nil
                    || onExportProvenance != nil {
                    CardSurface {
                        DisclosureGroup(isExpanded: $detailsExpanded) {
                            VStack(alignment: .leading, spacing: 12) {
                                if item.status == .active && item.price > 0 {
                                    resaleSimulatorSection
                                }
                                if let serial = item.serialNumber?.trimmingCharacters(in: .whitespacesAndNewlines), !serial.isEmpty {
                                    HStack(alignment: .center, spacing: 8) {
                                        Image(systemName: "barcode")
                                            .font(.caption)
                                            .foregroundStyle(theme.accentText)
                                        Text(String(format: NSLocalizedString("Serial: %@", comment: ""), serial))
                                            .font(.caption.monospaced())
                                            .foregroundStyle(theme.foreground)
                                            .textSelection(.enabled)
                                    }
                                }
                                if warranty.status != .none {
                                    HStack(alignment: .center, spacing: 8) {
                                        Image(systemName: "checkmark.shield")
                                            .font(.caption)
                                            .foregroundStyle(theme.accentText)
                                        Text(warrantyLabel)
                                            .font(.caption)
                                            .foregroundStyle(warranty.status == .expired ? .secondary : theme.foreground)
                                            .monospacedDigit()
                                    }
                                }
                                if let interval = item.maintenanceIntervalDays, interval > 0 {
                                    HStack(alignment: .center, spacing: 8) {
                                        Image(systemName: "wrench.and.screwdriver")
                                            .font(.caption)
                                            .foregroundStyle(theme.accentText)
                                        Text(String(
                                            format: NSLocalizedString("Maintenance every %lld days", comment: ""),
                                            interval
                                        ))
                                        .font(.caption)
                                        .foregroundStyle(theme.foreground)
                                        .monospacedDigit()
                                    }
                                }
                                if let receiptPhotoData {
                                    #if canImport(UIKit)
                                    if let image = UIImage(data: receiptPhotoData) {
                                        VStack(alignment: .leading, spacing: 6) {
                                            Text(String(localized: "Receipt"))
                                                .font(.caption.weight(.semibold))
                                                .foregroundStyle(.secondary)
                                            Image(uiImage: image)
                                                .resizable()
                                                .scaledToFit()
                                                .frame(maxHeight: 180)
                                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                                .accessibilityIdentifier("detail.receipt")
                                        }
                                    }
                                    #endif
                                }
                                if onExportProvenance != nil {
                                    Divider().opacity(0.25)
                                    Button {
                                        showingProvenanceOptions = true
                                    } label: {
                                        Label(String(localized: "Export Provenance PDF"), systemImage: "doc.richtext")
                                            .frame(maxWidth: .infinity)
                                    }
                                    .buttonStyle(.bordered)
                                    .tint(theme.accentText)
                                    .accessibilityIdentifier("detail.exportProvenance")
                                }
                            }
                            .padding(.top, 10)
                        } label: {
                            SectionTitle(String(localized: "Details & Provenance"))
                        }
                        .tint(theme.accentText)
                    }
                    .accessibilityIdentifier("detail.details")
                }

                if item.trackingMode == .perUse {
                    Button {
                        feedbackTick += 1
                        onAddUse()
                    } label: {
                        Label(String(localized: "+1 Use"), systemImage: "plus.circle")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(theme.accent)
                    .foregroundStyle(theme.buttonText)
                    .sensoryFeedback(.impact(weight: .light), trigger: feedbackTick)
                }

                if item.status == .active {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 12) {
                            retireButton
                            soldButton
                        }
                        VStack(spacing: 10) {
                            retireButton
                            soldButton
                        }
                    }
                } else if item.status != .considering {
                    restoreButton
                }

                deleteButton
            }
            .padding()
            .frame(maxWidth: 560, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(theme.background.ignoresSafeArea())
        // 退役/卖出的落章仪式：状态一变，印章轻落 + 一次成功触感（无彩带）。
        .sensoryFeedback(.success, trigger: item.status)
        .animation(
            reduceMotion || AmbientMotion.isUITesting
                ? nil
                : .spring(response: 0.4, dampingFraction: 0.75),
            value: item.status
        )
        .confirmationDialog(
            confirmationTitle,
            isPresented: Binding(
                get: { pendingConfirmation != nil },
                set: { if !$0 { pendingConfirmation = nil } }
            ),
            titleVisibility: .visible,
            presenting: pendingConfirmation
        ) { action in
            switch action {
            case .delete:
                Button(String(localized: "Delete"), role: .destructive) {
                    pendingConfirmation = nil
                    onDelete()
                }
            case .retire:
                Button(String(localized: "Mark Retired"), role: .destructive) {
                    pendingConfirmation = nil
                    onRetire()
                }
            }
            Button(String(localized: "Cancel"), role: .cancel) {
                pendingConfirmation = nil
            }
        }
        .navigationTitle(item.name)
        .sheet(isPresented: $showingAddEvent) {
            AddLedgerEventSheet(currencyCode: currencyCode) { event in
                onAddEvent(event)
                showingAddEvent = false
            }
            .applyTheme(theme)
        }
        .sheet(isPresented: $showingProvenanceOptions) {
            NavigationStack {
                Form {
                    Section {
                        Toggle(String(localized: "Hide purchase price"), isOn: $dossierHidePrice)
                        Toggle(String(localized: "Mask serial number"), isOn: $dossierMaskSerial)
                    } footer: {
                        Text(String(localized: "Exports a searchable vector PDF with ownership timeline and service log."))
                    }
                    Section {
                        Button {
                            showingProvenanceOptions = false
                            onExportProvenance?(dossierHidePrice, dossierMaskSerial)
                        } label: {
                            Label(String(localized: "Generate Provenance Dossier"), systemImage: "doc.text.magnifyingglass")
                                .frame(maxWidth: .infinity)
                        }
                        .accessibilityIdentifier("detail.provenance.generate")
                    }
                }
                .navigationTitle(String(localized: "Provenance Dossier"))
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(String(localized: "Cancel")) { showingProvenanceOptions = false }
                    }
                }
            }
            .presentationDetents([.medium])
            .applyTheme(theme)
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button { onShare(.singleItem) } label: {
                    Image(systemName: "square.and.arrow.up")
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(Text("Share"))
                .accessibilityIdentifier("detail.share")

                Button(String(localized: "Edit")) { onEdit() }
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
                    .accessibilityIdentifier("detail.edit")
            }
        }
    }

    private var serviceLogCard: some View {
        let sorted = item.events.sorted { $0.date > $1.date }
        let careTotal = OwnershipEngine.maintenanceCost(of: item)
        return CardSurface {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    SectionTitle(String(localized: "Service & Care Log"))
                    Spacer()
                    if careTotal > 0 {
                        Text("+\(CurrencyFormat.string(careTotal, code: currencyCode))")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(theme.accentText)
                            .monospacedDigit()
                    }
                }
                if sorted.isEmpty {
                    Text(String(localized: "Record repairs, battery swaps, or upgrades to keep a true lifetime ledger."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(sorted) { event in
                        HStack(alignment: .top, spacing: 10) {
                            Circle()
                                .fill(theme.accent)
                                .frame(width: 7, height: 7)
                                .padding(.top, 5)
                            VStack(alignment: .leading, spacing: 2) {
                                HStack {
                                    Text(event.title)
                                        .font(.subheadline.weight(.medium))
                                    Spacer(minLength: 4)
                                    if event.cost > 0 {
                                        Text("+\(CurrencyFormat.string(event.cost, code: currencyCode))")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(theme.accentText)
                                            .monospacedDigit()
                                    }
                                }
                                Text("\(event.kind.rawValue.capitalized) · \(event.date.formatted(date: .abbreviated, time: .omitted))")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                if !event.note.isEmpty {
                                    Text(event.note)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .contextMenu {
                            Button(role: .destructive) {
                                onDeleteEvent(event.id)
                            } label: {
                                Label(String(localized: "Delete"), systemImage: "trash")
                            }
                        }
                    }
                }
                Button {
                    showingAddEvent = true
                } label: {
                    Label(String(localized: "Log Service or Upgrade"), systemImage: "wrench.and.screwdriver")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(theme.accentText)
                .accessibilityIdentifier("detail.addEvent")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: 实拍氛围 Hero（无图退回主题微渐变 + SF Symbol 轮廓）

    private var hero: some View {
        ZStack(alignment: .bottomLeading) {
            if let data = photoData, let cgImage = Self.decode(data) {
                Image(decorative: cgImage, scale: 1)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                    .blur(radius: 22)
                    .overlay(theme.background.opacity(0.35))
                Image(decorative: cgImage, scale: 1)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 140)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .shadow(color: Color(red: 0.08, green: 0.08, blue: 0.08).opacity(0.25), radius: 14, y: 8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let art = LongownArt.image("lo-cat-\(item.category.rawValue)") {
                art
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                LinearGradient(
                    colors: [theme.accent.opacity(0.28), theme.accent.opacity(0.04)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Image(systemName: "shippingbox")
                    .font(.system(size: heroIconSize, weight: .light))
                    .foregroundStyle(theme.accent.opacity(0.5))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            LinearGradient(
                colors: [.clear, (photoData == nil ? theme.background : Color(red: 0.08, green: 0.08, blue: 0.08)).opacity(0.65)],
                startPoint: .center,
                endPoint: .bottom
            )
            VStack(alignment: .leading, spacing: 4) {
                Text(item.name)
                    .font(.title2.weight(.semibold))
                Text(item.category.rawValue.capitalized)
                    .font(.caption)
                    .opacity(0.75)
                CostRateText(
                    rate: rate,
                    currencyCode: currencyCode,
                    unit: unitLabel,
                    size: 34
                )
            }
            .foregroundStyle(photoData == nil ? theme.foreground : .white)
            .padding(18)
        }
        .frame(height: 184)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(alignment: .topTrailing) {
            if item.status != .active {
                stamp
                    .padding(14)
                    .transition(.scale.combined(with: .opacity))
            }
        }
    }

    /// 极简线框印章：RETIRED / SOLD · DAY n，轻落定格在 hero 右上角。
    private var stamp: some View {
        Text("\(item.status.rawValue.uppercased()) · DAY \(days)")
            .font(.caption.weight(.bold))
            .tracking(2)
            .foregroundStyle(theme.accentText)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(theme.accent.opacity(0.6), lineWidth: 1.2)
            )
            .rotationEffect(.degrees(-6))
            .background {
                if let paper = LongownArt.image("lo-retired-paper") {
                    paper
                        .resizable()
                        .scaledToFill()
                        .opacity(0.55)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                } else {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(theme.background.opacity(0.55))
                }
            }
            .accessibilityIdentifier("detail.stamp")
    }

    private static func decode(_ data: Data) -> CGImage? {
        PhotoThumbnailCache.shared.decodeThumbnail(data: data, maxPixelSize: 960)
    }

    private var milestoneLabel: String {
        guard let next = milestone.nextThreshold else {
            return String(localized: "All milestones reached")
        }
        if let days = milestone.daysToNext {
            return String(format: NSLocalizedString("%lld more days to %@ / day", comment: ""), days, CurrencyFormat.string(next, code: currencyCode))
        }
        return String(format: NSLocalizedString("Next: %@ / day", comment: ""), CurrencyFormat.string(next, code: currencyCode))
    }

    private var warrantyLabel: String {
        guard let remaining = warranty.remainingDays else { return String(localized: "No warranty date") }
        switch warranty.status {
        case .expired: return String(localized: "Warranty expired")
        case .expiringSoon: return String(format: NSLocalizedString("%lld days left — expiring soon", comment: ""), remaining)
        case .active: return String(format: NSLocalizedString("%lld days left", comment: ""), remaining)
        case .none: return String(localized: "No warranty date")
        }
    }

    /// Currency-scaled "one unit per day" target (scaled for JPY/KRW/VND).
    private var perDayUnit: Double {
        CurrencyFormat.milestoneScale(item.currencyCode)
    }

    /// Days until net cost ÷ days held falls to one unit / day (inclusive natural days).
    private var daysUntilOnePerDay: Int {
        let net = OwnershipEngine.netCost(of: item)
        let unit = perDayUnit
        guard net > unit else { return 0 }
        let targetDays = Int(ceil(net / unit))
        return max(0, targetDays - days)
    }

    private var isUnderOnePerDay: Bool {
        let unit = perDayUnit
        return rate <= unit || OwnershipEngine.netCost(of: item) <= unit
    }

    @ViewBuilder
    private var returnCountdownContent: some View {
        let unit = perDayUnit
        let one = CurrencyFormat.string(unit, code: item.currencyCode)
        let net = OwnershipEngine.netCost(of: item)
        let targetDays = max(1, Int(ceil(net / unit)))
        let reached = isUnderOnePerDay
        let remaining = daysUntilOnePerDay
        let fraction = reached ? 1 : min(1, max(0, Double(days) / Double(targetDays)))
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                SectionTitle(String(format: NSLocalizedString("Days to %@ / day", comment: ""), one))
                Spacer(minLength: 4)
                MilestoneMiniRing(
                    progress: fraction,
                    underOneDollar: reached,
                    accent: theme.accent
                )
            }
            if reached {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                    Text(String(format: NSLocalizedString("Already below %@ / day", comment: ""), one))
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(theme.accentText)
            } else {
                Text(String(format: NSLocalizedString("%lld more days to %@ / day", comment: ""), remaining, one))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(theme.foreground)
                    .monospacedDigit()
                ProgressBar(progress: fraction, height: 5)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("detail.returnCountdown")
    }

    private var confirmationTitle: String {
        switch pendingConfirmation {
        case .delete: return String(localized: "Delete this item?")
        case .retire: return String(localized: "Retire this item?")
        case nil: return ""
        }
    }

    private var retireButton: some View {
        Button { pendingConfirmation = .retire } label: {
            Label(String(localized: "Mark Retired"), systemImage: "archivebox")
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.bordered)
        .tint(theme.accentText)
        .accessibilityIdentifier("detail.retire")
    }

    private var restoreButton: some View {
        Button { onRestore() } label: {
            Label(String(localized: "Restore to Active"), systemImage: "arrow.uturn.backward")
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.borderedProminent)
        .tint(theme.accent)
        .foregroundStyle(theme.buttonText)
        .accessibilityIdentifier("detail.restore")
    }

    private var deleteButton: some View {
        Button(role: .destructive) { pendingConfirmation = .delete } label: {
            Label(String(localized: "Delete"), systemImage: "trash")
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.bordered)
        .tint(theme.accentText)
        .accessibilityIdentifier("detail.delete")
    }

    private var soldButton: some View {
        Button { onSold() } label: {
            Label(String(localized: "Mark Sold"), systemImage: "dollarsign.circle")
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.bordered)
        .tint(theme.accentText)
        .accessibilityIdentifier("detail.sold")
    }

    /// 展开区内不再自套 CardSurface：外层 Details 已经是一张卡，卡里套卡只会把纵向重量加回来。
    private var resaleSimulatorSection: some View {
        let simulatedRate = OwnershipEngine.simulatedNetDailyCost(of: item, estimatedResale: simulatedResale)
        let simulatedNet = max(0, item.price - simulatedResale)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionTitle(String(localized: "Resale"))
                Spacer()
                Text(CurrencyFormat.string(simulatedResale, code: item.currencyCode))
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
            }
            Slider(value: $simulatedResale, in: 0...max(1, item.price))
                .tint(theme.accentText)
            HStack {
                CostRateText(rate: simulatedRate, currencyCode: item.currencyCode, unit: unitLabel, size: 24)
                Spacer()
                Text(CurrencyFormat.string(simulatedNet, code: item.currencyCode))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            if let onShareResale {
                Button {
                    onShareResale(simulatedResale)
                } label: {
                    Label(String(localized: "Share Net Cost"), systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(theme.accentText)
                .accessibilityIdentifier("detail.shareResale")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct AddLedgerEventSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme

    let currencyCode: String
    let onSave: (ItemLedgerEvent) -> Void

    @State private var kind: LedgerEventKind = .maintenance
    @State private var title = ""
    @State private var costText = ""
    @State private var date = Date()
    @State private var note = ""

    private var cost: Double {
        max(0, Double(costText.replacingOccurrences(of: ",", with: ".")) ?? 0)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker(String(localized: "Type"), selection: $kind) {
                        Text(String(localized: "Maintenance")).tag(LedgerEventKind.maintenance)
                        Text(String(localized: "Upgrade")).tag(LedgerEventKind.upgrade)
                        Text(String(localized: "Care")).tag(LedgerEventKind.care)
                        Text(String(localized: "Warranty")).tag(LedgerEventKind.warranty)
                    }
                    TextField(String(localized: "Title (e.g. Battery Swap)"), text: $title)
                        .accessibilityIdentifier("event.title")
                    TextField("\(String(localized: "Cost")) (\(currencyCode))", text: $costText)
                        #if os(iOS)
                        .keyboardType(.decimalPad)
                        #endif
                        .accessibilityIdentifier("event.cost")
                    DatePicker(String(localized: "Date"), selection: $date, displayedComponents: .date)
                    TextField(String(localized: "Note (optional)"), text: $note)
                }
            }
            .navigationTitle(String(localized: "Log Service or Upgrade"))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Save")) {
                        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        onSave(ItemLedgerEvent(
                            date: date,
                            kind: kind,
                            title: trimmed,
                            cost: cost,
                            note: note.trimmingCharacters(in: .whitespacesAndNewlines)
                        ))
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("event.save")
                }
            }
        }
        .presentationDetents([.medium])
    }
}
