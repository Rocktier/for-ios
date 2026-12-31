import SwiftUI
import LongownCore

/// 买前精密游标尺（Pre-Buy Calibrator）：
/// Dieter Rams 工业仪器风格——两条机械游标尺调预期服役期（1–10 年）与残值率（0–70%），
/// 实时输出日均成本、跌破 1 单位/天的精确日期、账本真实参照物对比，以及虚线未来折旧曲线。
public struct PreBuyCalibratorSheet: View {
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let existingItems: [OwnedItem]
    private let defaultCurrency: String
    private let onSaveWatchlist: (OwnedItemDraft, Date) -> Void
    private let onShareThesis: (String, String, AcquisitionProjection) -> Void
    private let onClose: (() -> Void)?

    @State private var name = ""
    @State private var priceText = ""
    @State private var currencyCode: String
    @State private var category: ItemCategory = .tech
    @State private var expectedYears: Double = 4.0
    @State private var resalePercent: Double = 25.0
    @State private var tickTrigger = 0

    public init(
        existingItems: [OwnedItem],
        defaultCurrency: String = "USD",
        onSaveWatchlist: @escaping (OwnedItemDraft, Date) -> Void,
        onShareThesis: @escaping (String, String, AcquisitionProjection) -> Void,
        onClose: (() -> Void)? = nil
    ) {
        self.existingItems = existingItems
        self.defaultCurrency = defaultCurrency
        self._currencyCode = State(initialValue: defaultCurrency)
        self.onSaveWatchlist = onSaveWatchlist
        self.onShareThesis = onShareThesis
        self.onClose = onClose
    }

    private var price: Double {
        Double(priceText.replacingOccurrences(of: ",", with: ".")) ?? 0
    }

    private var projection: AcquisitionProjection {
        OwnershipEngine.projectAcquisition(
            price: price,
            expectedYears: expectedYears,
            expectedResaleRatio: resalePercent / 100.0,
            currencyCode: currencyCode,
            existingItems: existingItems
        )
    }

    private var canCommit: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && price > 0
    }

    private var unitTargetText: String {
        CurrencyFormat.string(CurrencyFormat.milestoneScale(currencyCode), code: currencyCode)
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    inputCard
                    readoutCard
                    slidersCard
                    futureCurveCard
                    actionButtons
                }
                .padding()
                .frame(maxWidth: 560, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .background(theme.background.ignoresSafeArea())
            #if os(iOS)
            .scrollDismissesKeyboard(.interactively)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .navigationTitle(String(localized: "Pre-Buy Calibrator"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: "Close")) {
                        if let onClose { onClose() } else { dismiss() }
                    }
                    .accessibilityIdentifier("calibrator.close")
                }
            }
            .sensoryFeedback(.selection, trigger: tickTrigger)
        }
        .accessibilityIdentifier("calibrator.sheet")
    }

    private var inputCard: some View {
        CardSurface {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(String(localized: "Candidate Item"))
                TextField(String(localized: "Name"), text: $name)
                    .accessibilityIdentifier("calibrator.name")
                    #if os(iOS)
                    .textFieldStyle(.roundedBorder)
                    #endif
                HStack(spacing: 10) {
                    TextField(String(localized: "Price"), text: $priceText)
                        .accessibilityIdentifier("calibrator.price")
                        #if os(iOS)
                        .keyboardType(.decimalPad)
                        .textFieldStyle(.roundedBorder)
                        #endif
                    Picker(String(localized: "Currency"), selection: $currencyCode) {
                        ForEach(CurrencyFormat.supportedCodes, id: \.self) { Text($0).tag($0) }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                }
                Picker(String(localized: "Category"), selection: $category) {
                    ForEach(ItemCategory.allCases, id: \.self) { cat in
                        Text(cat.rawValue.capitalized).tag(cat)
                    }
                }
                .pickerStyle(.menu)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var readoutCard: some View {
        CardSurface {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(String(localized: "Projected Daily Rate"))
                CostRateText(
                    rate: projection.projectedDailyCost,
                    currencyCode: currencyCode,
                    size: 36
                )
                HStack(spacing: 12) {
                    StatBlock(
                        value: CurrencyFormat.string(projection.projectedNetCost, code: currencyCode),
                        label: String(localized: "Projected Net Cost")
                    )
                    .frame(maxWidth: .infinity, alignment: .leading)
                    StatBlock(
                        value: String(format: "%.1f yr", expectedYears),
                        label: String(localized: "Expected Life")
                    )
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                Divider().opacity(0.25)
                if let hitDate = projection.dateReachingOnePerDay {
                    let formattedDate = hitDate.formatted(date: .abbreviated, time: .omitted)
                    HStack(spacing: 6) {
                        Image(systemName: "calendar.badge.clock")
                            .font(.caption)
                            .foregroundStyle(theme.accentText)
                        Text(String(
                            format: NSLocalizedString("Hits %@/day on %@", comment: ""),
                            unitTargetText,
                            formattedDate
                        ))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(theme.foreground)
                        .monospacedDigit()
                    }
                } else if price > 0 {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(theme.accentText)
                        Text(String(
                            format: NSLocalizedString("Already below %@ / day", comment: ""),
                            unitTargetText
                        ))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(theme.accentText)
                    }
                }
                if let bench = projection.nearestBenchmarkedItem {
                    let benchRate = CurrencyFormat.string(bench.itemDailyCost, code: currencyCode)
                    let text = bench.deltaRatio <= 0
                        ? String(format: NSLocalizedString("Cheaper per day than %@ (%@/day)", comment: ""), bench.itemName, benchRate)
                        : String(format: NSLocalizedString("More per day than %@ (%@/day)", comment: ""), bench.itemName, benchRate)
                    HStack(spacing: 6) {
                        Image(systemName: "scalemass")
                            .font(.caption)
                            .foregroundStyle(theme.accentText)
                        Text(text)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var slidersCard: some View {
        CardSurface {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(String(localized: "Calibration"))
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(String(localized: "Expected Life"))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(String(format: "%.1f yrs", expectedYears))
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(theme.accentText)
                    }
                    Slider(value: $expectedYears, in: 1.0...10.0, step: 0.5)
                        .tint(theme.accent)
                        .onChange(of: expectedYears) { _, _ in
                            if !reduceMotion { tickTrigger += 1 }
                        }
                    rulerTicks(count: 19)
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(String(localized: "Expected Resale"))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(Int(resalePercent))%")
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(theme.accentText)
                    }
                    Slider(value: $resalePercent, in: 0...70, step: 5)
                        .tint(theme.accent)
                        .onChange(of: resalePercent) { _, _ in
                            if !reduceMotion { tickTrigger += 1 }
                        }
                    rulerTicks(count: 15)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// 精密机械刻度标尺装饰（Dieter Rams 风格）
    private func rulerTicks(count: Int) -> some View {
        HStack(spacing: 0) {
            ForEach(0..<count, id: \.self) { index in
                Rectangle()
                    .fill(theme.foreground.opacity(index % 2 == 0 ? 0.28 : 0.12))
                    .frame(width: 1, height: index % 2 == 0 ? 7 : 4)
                if index < count - 1 {
                    Spacer(minLength: 0)
                }
            }
        }
        .accessibilityHidden(true)
    }

    private var futureCurveCard: some View {
        CardSurface {
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(String(localized: "Projected Decay"))
                GeometryReader { proxy in
                    let size = proxy.size
                    let totalDays = max(30, Int((expectedYears * 365).rounded()))
                    let pts = CostDecaySeries.points(
                        netCost: max(projection.projectedNetCost, 1),
                        daysHeld: totalDays,
                        samples: 36,
                        scale: .squareRoot
                    )
                    let top = max(pts.first?.rate ?? 1, 1e-9)
                    let bottom = max(0, min(pts.last?.rate ?? 0, top))
                    let span = max(top - bottom, 1e-9)
                    ZStack(alignment: .topLeading) {
                        Path { path in
                            path.move(to: CGPoint(x: 0, y: size.height - 0.5))
                            path.addLine(to: CGPoint(x: size.width, y: size.height - 0.5))
                        }
                        .stroke(theme.foreground.opacity(0.12), lineWidth: 1)

                        Path { path in
                            for (idx, pt) in pts.enumerated() {
                                let x = CGFloat(idx) / CGFloat(max(1, pts.count - 1)) * size.width
                                let norm = (top - min(max(pt.rate, bottom), top)) / span
                                let y = CGFloat(norm) * (size.height - 8) + 4
                                if idx == 0 {
                                    path.move(to: CGPoint(x: x, y: y))
                                } else {
                                    path.addLine(to: CGPoint(x: x, y: y))
                                }
                            }
                        }
                        .stroke(
                            theme.accent,
                            style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [5, 4])
                        )
                    }
                }
                .frame(height: 84)
                HStack {
                    Text(String(localized: "Day 1"))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(String(format: "%.1f yrs", expectedYears))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var actionButtons: some View {
        VStack(spacing: 10) {
            Button {
                let until = Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()
                let draft = OwnedItemDraft(
                    name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                    price: price,
                    currencyCode: currencyCode,
                    purchasedAt: Date(),
                    category: category,
                    status: .considering,
                    coolingOffUntil: until
                )
                onSaveWatchlist(draft, until)
            } label: {
                Label(String(localized: "Save to 7-Day Watchlist"), systemImage: "clock.badge.checkmark")
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .tint(theme.accent)
            .foregroundStyle(theme.buttonText)
            .disabled(!canCommit)
            .accessibilityIdentifier("calibrator.saveWatchlist")

            Button {
                onShareThesis(
                    name.trimmingCharacters(in: .whitespacesAndNewlines),
                    currencyCode,
                    projection
                )
            } label: {
                Label(String(localized: "Share Purchase Thesis"), systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.bordered)
            .tint(theme.accentText)
            .disabled(!canCommit)
            .accessibilityIdentifier("calibrator.shareThesis")
        }
    }
}
