import Foundation

/// One formatter for every money surface. Never concatenate a hardcoded "$".
public enum CurrencyFormat {
    /// ISO 4217 codes with no meaningful fraction (used by JP/KR/VN etc.).
    public static let zeroDecimalCodes: Set<String> = [
        "JPY", "KRW", "VND", "IDR", "CLP", "ISK", "BIF", "DJF",
        "GNF", "KMF", "PYG", "RWF", "UGX", "VUV", "XAF", "XOF", "XPF",
    ]

    /// Every currency picker in the app reads this one list.
    public static let supportedCodes: [String] = [
        "USD", "EUR", "GBP", "JPY", "KRW", "CNY", "HKD", "TWD", "SGD",
        "AUD", "CAD", "VND", "THB", "MYR", "IDR", "BRL", "MXN", "AED",
        "SAR", "CHF", "SEK", "NOK", "DKK", "PLN", "TRY", "ZAR",
    ]

    /// Scales "1 unit per day" milestones to a comparable value in zero-decimal
    /// currencies (¥100, ₩1,000, ₫10,000 ≈ one dollar-class unit).
    public static func milestoneScale(_ code: String) -> Double {
        switch code.uppercased() {
        case "JPY": return 100
        case "KRW": return 1_000
        case "VND": return 10_000
        case "IDR": return 10_000
        default: return 1
        }
    }

    public static func usesZeroDecimals(_ code: String) -> Bool {
        zeroDecimalCodes.contains(code)
    }

    public static func string(_ amount: Double, code: String) -> String {
        let value = Decimal(max(0, amount))
        if usesZeroDecimals(code) {
            return value.formatted(.currency(code: code).precision(.fractionLength(0)))
        }
        return value.formatted(.currency(code: code).precision(.fractionLength(2)))
    }
}
