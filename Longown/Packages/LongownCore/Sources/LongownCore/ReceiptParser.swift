import Foundation

/// 离线小票 OCR 结果的结构化字段（纯函数，无 Vision 依赖，便于 CoreTests 回归）。
public struct ReceiptParseResult: Sendable, Equatable {
    public var merchantOrName: String?
    public var total: Double?
    public var date: Date?

    public init(merchantOrName: String? = nil, total: Double? = nil, date: Date? = nil) {
        self.merchantOrName = merchantOrName
        self.total = total
        self.date = date
    }
}

/// 把小票 OCR 文本行解析出商品/商户名、总金额与购买日期。完全本地、确定性规则。
public enum ReceiptParser {
    private static let totalKeywords = [
        "total", "grand total", "amount due", "balance due", "sum", "to pay",
        "合計", "合计", "总计", "總計", "total ttc", "montant total", "gesamt", "summe",
    ]

    public static func parse(lines: [String], now: Date = Date()) -> ReceiptParseResult {
        let cleaned = lines
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !cleaned.isEmpty else { return ReceiptParseResult() }

        let total = parseTotal(from: cleaned)
        let date = parseDate(from: cleaned, now: now)
        let name = parseName(from: cleaned)
        return ReceiptParseResult(merchantOrName: name, total: total, date: date)
    }

    // MARK: - Amount

    private static let totalExclusionKeywords = [
        "subtotal", "sub total", "sub-total",
        "total items", "total item", "total saved",
        "total quantity", "total qty", "items total", "item total",
    ]

    private static func parseTotal(from lines: [String]) -> Double? {
        let keywordLines = lines.filter { line in
            let lower = line.lowercased()
            if totalExclusionKeywords.contains(where: { lower.contains($0) }) { return false }
            return totalKeywords.contains { lower.contains($0) }
        }
        let keywordAmounts = keywordLines.flatMap { amounts(in: stripDates(from: $0)) }
        if let last = keywordAmounts.last, last > 0 { return last }

        let allAmounts = lines
            .flatMap { amounts(in: stripDates(from: $0)) }
            .filter { $0 > 0 && $0 < 10_000_000 }
        return allAmounts.max()
    }

    private static func stripDates(from line: String) -> String {
        var result = line
        for pattern in [#"(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})"#, #"(\d{1,2})[-/.](\d{1,2})[-/.](\d{4})"#] {
            if let regex = try? NSRegularExpression(pattern: pattern) {
                result = regex.stringByReplacingMatches(
                    in: result,
                    range: NSRange(location: 0, length: (result as NSString).length),
                    withTemplate: " "
                )
            }
        }
        return result
    }

    /// 提取一行里的所有金额。处理 `1,299.00` / `1.299,00` / `12,50` 等写法。
    static func amounts(in line: String) -> [Double] {
        guard let regex = try? NSRegularExpression(pattern: #"[0-9][0-9.,' ]*[0-9]|[0-9]"#) else { return [] }
        let ns = line as NSString
        let matches = regex.matches(in: line, range: NSRange(location: 0, length: ns.length))
        return matches.compactMap { match in
            normalizeAmount(ns.substring(with: match.range))
        }
    }

    static func normalizeAmount(_ raw: String) -> Double? {
        var s = raw.replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "'", with: "")
        if s.isEmpty { return nil }
        let hasComma = s.contains(",")
        let hasDot = s.contains(".")
        if hasComma && hasDot {
            if let lastComma = s.lastIndex(of: ","), let lastDot = s.lastIndex(of: ".") {
                if lastComma > lastDot {
                    s = s.replacingOccurrences(of: ".", with: "")
                    s = s.replacingOccurrences(of: ",", with: ".")
                } else {
                    s = s.replacingOccurrences(of: ",", with: "")
                }
            }
        } else if hasComma {
            let parts = s.split(separator: ",", omittingEmptySubsequences: false)
            if parts.count > 2 || (parts.last?.count ?? 0) != 2 {
                s = s.replacingOccurrences(of: ",", with: "")
            } else {
                s = s.replacingOccurrences(of: ",", with: ".")
            }
        }
        // 多个小数点视为分隔符误识别，保留最后一个
        let dots = s.split(separator: ".", omittingEmptySubsequences: false)
        if dots.count > 2 {
            s = dots.dropLast().joined().replacingOccurrences(of: ".", with: "") + "." + (dots.last ?? "")
        }
        return Double(s)
    }

    // MARK: - Date

    private static func parseDate(from lines: [String], now: Date) -> Date? {
        let patterns = [
            #"(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})"#,
            #"(\d{1,2})[-/.](\d{1,2})[-/.](\d{4})"#,
        ]
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        let earliest = calendar.date(byAdding: .year, value: -10, to: now) ?? now

        for line in lines {
            for (index, pattern) in patterns.enumerated() {
                guard let regex = try? NSRegularExpression(pattern: pattern) else { continue }
                let ns = line as NSString
                for match in regex.matches(in: line, range: NSRange(location: 0, length: ns.length)) {
                    let groups = (1...3).map { ns.substring(with: match.range(at: $0)) }
                    guard let g1 = Int(groups[0]), let g2 = Int(groups[1]), let g3 = Int(groups[2]) else { continue }
                    let year = index == 0 ? g1 : g3
                    var month = index == 0 ? g2 : g1
                    var day = index == 0 ? g3 : g2
                    if index == 1 {
                        let matched = ns.substring(with: match.range)
                        // Day-first when the first field cannot be a month, or when
                        // the receipt uses dots (European DD.MM.YYYY convention).
                        if (g1 > 12 && g2 <= 12) || (matched.contains(".") && g2 <= 12) {
                            month = g2
                            day = g1
                        }
                    }
                    guard (1900...2100).contains(year), (1...12).contains(month), (1...31).contains(day) else { continue }
                    var comps = DateComponents()
                    comps.year = year
                    comps.month = month
                    comps.day = day
                    if let date = calendar.date(from: comps), date <= now, date >= earliest {
                        return date
                    }
                }
            }
        }
        return nil
    }

    // MARK: - Name

    private static func parseName(from lines: [String]) -> String? {
        for line in lines {
            let lower = line.lowercased()
            if totalKeywords.contains(where: { lower.contains($0) }) { continue }
            if parseDateOnly(line) != nil { continue }
            // 纯金额行跳过
            let amountChars = CharacterSet(charactersIn: "0123456789.,$€£¥₹₩₺₽+- ")
            if line.unicodeScalars.allSatisfy({ amountChars.contains($0) }) { continue }
            let letters = line.unicodeScalars.filter { CharacterSet.letters.contains($0) }.count
            if letters >= 2 {
                return String(line.prefix(60))
            }
        }
        return nil
    }

    private static func parseDateOnly(_ line: String) -> Date? {
        let patterns = [
            #"(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})"#,
            #"(\d{1,2})[-/.](\d{1,2})[-/.](\d{4})"#,
        ]
        for pattern in patterns where line.range(of: pattern, options: .regularExpression) != nil {
            return Date(timeIntervalSince1970: 0)
        }
        return nil
    }
}
