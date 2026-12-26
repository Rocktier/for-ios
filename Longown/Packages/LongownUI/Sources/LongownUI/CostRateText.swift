import SwiftUI
import LongownCore

/// The one money surface. Always monospaced, zero-decimal aware, never a hand-built "$".
public struct CostRateText: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var scaleBase: CGFloat = 34

    let rate: Double
    let currencyCode: String
    let unit: String
    /// 传入时启用金融级三级排版：小数位缩至 70% 且 75% 透明度。
    /// nil 保留旧版单行（调用方给的是 Font，取不出 size，比例无从推算）。
    var size: CGFloat?

    public init(
        rate: Double,
        currencyCode: String,
        unit: String = String(localized: "day"),
        size: CGFloat? = nil
    ) {
        self.rate = rate
        self.currencyCode = currencyCode
        self.unit = unit
        self.size = size
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            if let size {
                ladder(size)
            } else {
                Text(CurrencyFormat.string(rate, code: currencyCode))
                    .font(.system(size: scaleBase, weight: .semibold))
                    .monospacedDigit()
                    .contentTransition(.numericText(countsDown: true))
                    .minimumScaleFactor(0.6)
                    .animation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.86), value: rate)
            }
            Text("/ \(unit)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }

    /// 整数大号、小数缩小降透。按十进制分隔符切分，不做币符位置假设：
    /// 币符留在整数段，符号在前在后都读得通，10 种语言都不破版。
    @ViewBuilder
    private func ladder(_ size: CGFloat) -> some View {
        let resolvedSize = size * scaleBase / 34
        let text = CurrencyFormat.string(rate, code: currencyCode)
        let separator = Locale.current.decimalSeparator ?? "."
        let split = text.range(of: separator, options: .backwards)
        // Keep trailing currency symbols (e.g. "€", "₫", "ر.س") at full size:
        // only the decimal separator + fractional digits get the small treatment.
        let lastDigit = text.lastIndex(where: { $0.isNumber })
        let decimalRange: Range<String.Index>? = {
            guard let split, let lastDigit, split.lowerBound < lastDigit else { return nil }
            return split.lowerBound..<text.index(after: lastDigit)
        }()
        let suffixStart = lastDigit.map { text.index(after: $0) } ?? text.endIndex
        let suffix = String(text[suffixStart...])
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            if let decimalRange {
                Text(String(text[..<decimalRange.lowerBound]))
                    .font(.system(size: resolvedSize, weight: .semibold))
                    .minimumScaleFactor(0.55)
                    .contentTransition(.numericText(countsDown: true))
                Text(String(text[decimalRange]))
                    .font(.system(size: resolvedSize * 0.7, weight: .semibold))
                    .opacity(0.75)
                    .minimumScaleFactor(0.55)
                    .contentTransition(.numericText(countsDown: true))
                if !suffix.isEmpty {
                    Text(suffix)
                        .font(.system(size: resolvedSize, weight: .semibold))
                }
            } else {
                Text(text)
                    .font(.system(size: resolvedSize, weight: .semibold))
                    .minimumScaleFactor(0.55)
                    .contentTransition(.numericText(countsDown: true))
            }
        }
        .monospacedDigit()
        .animation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.86), value: rate)
    }
}
