import SwiftUI

struct Currency: Identifiable {
    let id: String
    let code: String
    let name: String
    let symbol: String
    let rateToCNY: Double // 1 CNY = X this currency
}

// Exchange rates as of 2026, static bundled rates for offline use
let Currencies: [Currency] = [
    Currency(id: "usd", code: "USD", name: "US Dollar", symbol: "$", rateToCNY: 0.14),
    Currency(id: "eur", code: "EUR", name: "Euro", symbol: "€", rateToCNY: 0.13),
    Currency(id: "gbp", code: "GBP", name: "British Pound", symbol: "£", rateToCNY: 0.11),
    Currency(id: "jpy", code: "JPY", name: "Japanese Yen", symbol: "¥", rateToCNY: 20.5),
    Currency(id: "krw", code: "KRW", name: "South Korean Won", symbol: "₩", rateToCNY: 185),
    Currency(id: "hkd", code: "HKD", name: "Hong Kong Dollar", symbol: "HK$", rateToCNY: 1.09),
    Currency(id: "twd", code: "TWD", name: "Taiwan Dollar", symbol: "NT$", rateToCNY: 4.45),
    Currency(id: "sgd", code: "SGD", name: "Singapore Dollar", symbol: "S$", rateToCNY: 0.19),
    Currency(id: "aud", code: "AUD", name: "Australian Dollar", symbol: "A$", rateToCNY: 0.21),
    Currency(id: "cad", code: "CAD", name: "Canadian Dollar", symbol: "C$", rateToCNY: 0.19),
    Currency(id: "chf", code: "CHF", name: "Swiss Franc", symbol: "Fr", rateToCNY: 0.12),
    Currency(id: "rub", code: "RUB", name: "Russian Ruble", symbol: "₽", rateToCNY: 12.5),
    Currency(id: "thb", code: "THB", name: "Thai Baht", symbol: "฿", rateToCNY: 4.9),
    Currency(id: "myr", code: "MYR", name: "Malaysian Ringgit", symbol: "RM", rateToCNY: 0.65),
    Currency(id: "idr", code: "IDR", name: "Indonesian Rupiah", symbol: "Rp", rateToCNY: 2150),
]

@MainActor
final class CurrencyConverterViewModel: ObservableObject {
    enum Direction: String, Sendable {
        case cnyToForeign
        case foreignToCny
    }

    @Published var selectedCurrency: Currency?
    @Published var cnyAmount: String = ""
    @Published var convertedAmount: Double = 0
    @Published var direction: Direction = .cnyToForeign

    static let quickCNYAmounts: [Int] = [10, 20, 50, 100, 200]

    init() {
        // Default to the traveller's own currency when it is in the bundled
        // list, otherwise USD. Leaving it nil made the converter look broken
        // until the user guessed they had to tap a chip first.
        let localCode = Locale.current.currency?.identifier.uppercased()
        selectedCurrency = Currencies.first { $0.code == localCode }
            ?? Currencies.first { $0.code == "USD" }
    }

    func selectCurrency(_ currency: Currency) {
        selectedCurrency = currency
        convert()
    }

    func swapDirection() {
        direction = direction == .cnyToForeign ? .foreignToCny : .cnyToForeign
        convert()
    }

    func applyQuickAmount(_ value: Int) {
        direction = .cnyToForeign
        cnyAmount = "\(value)"
        convert()
    }

    func convert() {
        guard let selected = selectedCurrency,
              let input = Double(cnyAmount.replacingOccurrences(of: ",", with: ".")) else {
            convertedAmount = 0
            return
        }
        switch direction {
        case .cnyToForeign:
            convertedAmount = input * selected.rateToCNY
        case .foreignToCny:
            convertedAmount = cnyFromConverted(input)
        }
    }

    func cnyFromConverted(_ amount: Double) -> Double {
        guard let selected = selectedCurrency, selected.rateToCNY > 0 else { return 0 }
        return amount / selected.rateToCNY
    }

    var formattedResult: String {
        guard let selected = selectedCurrency else { return "" }
        if convertedAmount == 0 {
            return ""
        }
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = direction == .cnyToForeign ? selected.code : "CNY"
        formatter.maximumFractionDigits = 2
        let fallbackSymbol = direction == .cnyToForeign ? selected.symbol : "¥"
        return formatter.string(from: NSNumber(value: convertedAmount)) ?? "\(fallbackSymbol)\(String(format: "%.2f", convertedAmount))"
    }
}

struct CurrencyConverterView: View {
    @StateObject private var vm = CurrencyConverterViewModel()
    @FocusState private var amountFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.md) {
            DesignSystem.sectionLabel("Currency Converter")

            Text("Select your currency:")
                .font(DesignSystem.Typeface.caption)
                .foregroundStyle(DesignSystem.textSecondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: DesignSystem.Space.sm) {
                    ForEach(Currencies) { currency in
                        Button {
                            vm.selectCurrency(currency)
                        } label: {
                            VStack(spacing: 2) {
                                Text(currency.code)
                                    .font(DesignSystem.Typeface.caption.weight(.semibold))
                                    .foregroundStyle(vm.selectedCurrency?.id == currency.id ? DesignSystem.textOnAccent : DesignSystem.textPrimary)
                                Text(currency.name.components(separatedBy: " ").first!)
                                    .font(DesignSystem.Typeface.caption2)
                                    .foregroundStyle(vm.selectedCurrency?.id == currency.id ? DesignSystem.textOnAccent.opacity(0.75) : DesignSystem.textTertiary)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                vm.selectedCurrency?.id == currency.id
                                    ? DesignSystem.accent
                                    : DesignSystem.surfaceMuted
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }
                }
                .padding(.horizontal, 2)
            }

            if let selected = vm.selectedCurrency {
                VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
                    HStack {
                        Text(vm.direction == .cnyToForeign
                             ? "Amount in Chinese Yuan (CNY):"
                             : "Amount in \(selected.name) (\(selected.code)):")
                            .font(DesignSystem.Typeface.caption)
                            .foregroundStyle(DesignSystem.textSecondary)
                        Spacer()
                        Button {
                            Haptic.selection()
                            vm.swapDirection()
                        } label: {
                            Label(
                                vm.direction == .cnyToForeign ? "CNY ⇄ \(selected.code)" : "\(selected.code) ⇄ CNY",
                                systemImage: "arrow.left.arrow.right"
                            )
                            .font(DesignSystem.Typeface.caption.weight(.semibold))
                            .foregroundStyle(DesignSystem.accent)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(DesignSystem.accentLight))
                        }
                        .buttonStyle(PressScaleButtonStyle())
                        .accessibilityIdentifier("currency.swap")
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: DesignSystem.Space.xs) {
                            ForEach(CurrencyConverterViewModel.quickCNYAmounts, id: \.self) { amount in
                                Button {
                                    Haptic.selection()
                                    vm.applyQuickAmount(amount)
                                } label: {
                                    Text("¥\(amount)")
                                        .font(DesignSystem.Typeface.caption.weight(.semibold))
                                        .monospacedDigit()
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(Capsule().fill(DesignSystem.surfaceMuted))
                                        .foregroundStyle(DesignSystem.textPrimary)
                                }
                                .buttonStyle(PressScaleButtonStyle())
                            }
                        }
                    }

                    TextField(
                        vm.direction == .cnyToForeign ? "Enter CNY amount" : "Enter \(selected.code) amount",
                        text: $vm.cnyAmount
                    )
                        .keyboardType(.decimalPad)
                        .focused($amountFocused)
                        .padding()
                        .background(DesignSystem.surfaceMuted)
                        .clipShape(RoundedRectangle(cornerRadius: DesignSystem.Radius.md, style: .continuous))
                        .onChange(of: vm.cnyAmount) { _, _ in
                            vm.convert()
                        }
                        #if os(iOS)
                        // `.decimalPad` has no return key, so without a Done
                        // accessory the keyboard cannot be dismissed. Only
                        // mount the bar while this field is focused: otherwise
                        // searching Survival shows a dead Done button.
                        .toolbar {
                            if amountFocused {
                                ToolbarItemGroup(placement: .keyboard) {
                                    Spacer()
                                    Button("Done") {
                                        amountFocused = false
                                    }
                                    .accessibilityIdentifier("currency.done")
                                }
                            }
                        }
                        #endif

                    if !vm.cnyAmount.isEmpty, !vm.formattedResult.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Result:")
                                .font(DesignSystem.Typeface.caption)
                                .foregroundStyle(DesignSystem.textSecondary)
                            Text(vm.formattedResult)
                                .font(DesignSystem.Typeface.title.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(DesignSystem.textPrimary)
                        }
                        .padding(.top, 4)
                    }

                    if vm.convertedAmount > 0 {
                        Text(String(format: "Rate: 1 CNY = %.4f %@", selected.rateToCNY, selected.code))
                            .font(DesignSystem.Typeface.caption2)
                            .foregroundStyle(DesignSystem.textTertiary)
                    }
                }
            }

            Text("Rates are static (2026). For precise calculations, use your bank's app.")
                .font(DesignSystem.Typeface.caption2)
                .foregroundStyle(DesignSystem.textTertiary)
        }
    }
}