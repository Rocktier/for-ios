import Foundation

/// One formatter for every money surface. Never concatenate a hardcoded "$".
public enum CurrencyFormat {
    /// ISO 4217 codes with no meaningful fraction (used by JP/KR/VN etc.).
    public static let zeroDecimalCodes: Set<String> = [
        "JPY", "KRW", "VND", "CLP", "ISK", "BIF", "DJF",
        "GNF", "KMF", "PYG", "RWF", "UGX", "VUV", "XAF", "XOF", "XPF",
    ]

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
