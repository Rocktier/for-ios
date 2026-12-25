import Foundation

public struct RawLine: Equatable, Sendable {
    public var text: String
    public var page: Int

    public init(text: String, page: Int = 0) {
        self.text = text
        self.page = page
    }
}

public enum ReflowedKind: String, Codable, Sendable {
    case paragraph = "paragraph"
    case heading = "heading"
    case listItem = "listitem"
    case table = "table"
}

public struct ReflowedBlock: Equatable, Sendable {
    public var kind: ReflowedKind
    public var text: String
    public var page: Int
    public var level: Int
    public var rows: [[String]]?

    public init(kind: ReflowedKind, text: String, page: Int = 0, level: Int = 0, rows: [[String]]? = nil) {
        self.kind = kind
        self.text = text
        self.page = page
        self.level = level
        self.rows = rows
    }
}

private enum ReflowRegex {
    static let listMarkers: [NSRegularExpression] = [
        #"^[•·▪◦‣∙●○■□]\s*"#,
        #"^[-–—*+]\s+"#,
        #"^[\(（][0-9]{1,3}[\)）]\s*"#,
        #"^[0-9]{1,3}[.)]\s+"#,
        #"^[0-9]{1,3}、\s*"#,
        #"^[①-⑳]\s*"#,
        #"^[a-zA-Z][.)]\s+"#,
        #"^\[[ xX]\]\s+"#
    ].map { try! NSRegularExpression(pattern: $0) }

    static let pageNumbers: [NSRegularExpression] = [
        try! NSRegularExpression(pattern: #"^[-–—]?\s*[0-9]{1,4}\s*[-–—]?$"#),
        try! NSRegularExpression(pattern: #"^(第\s*[0-9]+\s*页(\s*/\s*共?\s*[0-9]+\s*页)?|共\s*[0-9]+\s*页)$"#),
        try! NSRegularExpression(pattern: #"^[0-9]{1,4}\s*/\s*[0-9]{1,4}$"#),
        try! NSRegularExpression(pattern: #"^(page|p\.)\s*[0-9]{1,4}(\s*(of|/)\s*[0-9]{1,4})?$"#, options: .caseInsensitive)
    ]

    static let pureNumberLine = try! NSRegularExpression(pattern: #"^[-–—]?\s*[0-9]{1,4}\s*[-–—]?$"#)
    static let headingChapter = try! NSRegularExpression(pattern: #"^第[一二三四五六七八九十百千0-9]+[章节篇部卷]"#)
    static let headingTriple = try! NSRegularExpression(pattern: #"^[0-9]{1,2}\.[0-9]{1,2}\.[0-9]{1,2}(\s|$)"#)
    static let headingDouble = try! NSRegularExpression(pattern: #"^[0-9]{1,2}\.[0-9]{1,2}(\s|$)"#)
    static let headingChineseNum = try! NSRegularExpression(pattern: #"^[一二三四五六七八九十]+[、.．]"#)
    static let headingArabicNum = try! NSRegularExpression(pattern: #"^[0-9]{1,2}[、.．]\s*\S"#)

    static let sentenceEndChars: Set<UInt16> = Set("。！？；：，、.!?;:,）)】」』》%".utf16)
    static let closingQuoteChars: Set<UInt16> = Set([0x22, 0x201D, 0x300D, 0x300F, 0xFF09, 0x29, 0x3011])
}

private func stringFromUTF16(_ units: [UInt16]) -> String {
    String(decoding: units, as: UTF16.self)
}

private func isJSWhitespace(_ unit: UInt16) -> Bool {
    switch unit {
    case 0x0009, 0x000A, 0x000B, 0x000C, 0x000D, 0x0020, 0x00A0, 0x1680,
         0x2028, 0x2029, 0x202F, 0x205F, 0x3000, 0xFEFF:
        return true
    case 0x2000...0x200A:
        return true
    default:
        return false
    }
}

private func trimJSUnits(_ units: [UInt16]) -> [UInt16] {
    var start = 0
    var end = units.count
    while start < end && isJSWhitespace(units[start]) { start += 1 }
    while end > start && isJSWhitespace(units[end - 1]) { end -= 1 }
    return Array(units[start..<end])
}

private func trimJS(_ text: String) -> String {
    stringFromUTF16(trimJSUnits(Array(text.utf16)))
}

private func matchesAny(_ regexes: [NSRegularExpression], _ text: String) -> Bool {
    let range = NSRange(location: 0, length: text.utf16.count)
    return regexes.contains { $0.firstMatch(in: text, options: [], range: range) != nil }
}

private func matches(_ regex: NSRegularExpression, _ text: String) -> Bool {
    regex.firstMatch(in: text, options: [], range: NSRange(location: 0, length: text.utf16.count)) != nil
}

private func isCjkUnit(_ unit: UInt16) -> Bool {
    (unit >= 0x4E00 && unit <= 0x9FFF) || (unit >= 0x3400 && unit <= 0x4DBF) ||
        (unit >= 0x3000 && unit <= 0x303F) || (unit >= 0x3040 && unit <= 0x30FF) ||
        (unit >= 0xAC00 && unit <= 0xD7AF) || (unit >= 0xF900 && unit <= 0xFAFF)
}

// MARK: - Recognition helpers

public func isPageNumberLine(_ text: String) -> Bool {
    let t = trimJS(text)
    let len = t.utf16.count
    if len == 0 || len > 24 {
        return false
    }
    return matchesAny(ReflowRegex.pageNumbers, t)
}

public func isListItemStart(_ text: String) -> Bool {
    let t = trimJS(text)
    if t.isEmpty {
        return false
    }
    return matchesAny(ReflowRegex.listMarkers, t)
}

public func stripListMarker(_ text: String) -> String {
    var t = trimJS(text)
    for regex in ReflowRegex.listMarkers {
        t = removeFirstMatch(regex, from: t)
    }
    return trimJS(t)
}

private func removeFirstMatch(_ regex: NSRegularExpression, from text: String) -> String {
    let range = NSRange(location: 0, length: text.utf16.count)
    guard let match = regex.firstMatch(in: text, options: [], range: range), match.range.location == 0 else {
        return text
    }
    let units = Array(text.utf16)
    let matched = match.range.length
    if matched >= units.count {
        return ""
    }
    return stringFromUTF16(Array(units[matched...]))
}

public func endsWithSentencePunct(_ text: String) -> Bool {
    var units = trimJSUnits(Array(text.utf16))
    while let last = units.last, ReflowRegex.closingQuoteChars.contains(last) {
        units = trimJSUnits(Array(units.dropLast()))
    }
    guard let last = units.last else {
        return false
    }
    return ReflowRegex.sentenceEndChars.contains(last)
}

public func isBlankLine(_ text: String) -> Bool {
    trimJS(text).isEmpty
}

public func inferHeadingLevel(_ text: String) -> Int {
    let t = trimJS(text)
    if matches(ReflowRegex.headingChapter, t) { return 1 }
    if matches(ReflowRegex.headingTriple, t) { return 3 }
    if matches(ReflowRegex.headingDouble, t) { return 2 }
    if matches(ReflowRegex.headingChineseNum, t) { return 2 }
    if matches(ReflowRegex.headingArabicNum, t) { return 1 }
    return 2
}

public func looksLikeHeading(_ lines: [RawLine], _ i: Int) -> Bool {
    guard i >= 0 && i < lines.count else {
        return false
    }
    let t = trimJS(lines[i].text)
    let len = t.utf16.count
    if len == 0 || len > 40 {
        return false
    }
    if endsWithSentencePunct(t) {
        return false
    }
    if isListItemStart(t) {
        return false
    }
    if matches(ReflowRegex.pureNumberLine, t) {
        return false
    }

    var next = -1
    var k = i + 1
    while k < lines.count {
        if !isBlankLine(lines[k].text) {
            next = k
            break
        }
        k += 1
    }
    if next < 0 {
        return false
    }
    let nextLen = trimJS(lines[next].text).utf16.count
    return nextLen > len + 8
}

// MARK: - Reflow pipeline

public func reflowParagraphs(_ lines: [RawLine], inferHeadings: Bool) -> [ReflowedBlock] {
    var out: [ReflowedBlock] = []
    var i = 0

    while i < lines.count {
        let line = lines[i]

        if isBlankLine(line.text) {
            i += 1
            continue
        }

        if isPageNumberLine(line.text) {
            out.append(ReflowedBlock(
                kind: .paragraph,
                text: normalizeSpaces(line.text),
                page: line.page,
                level: 0
            ))
            i += 1
            continue
        }

        if inferHeadings && looksLikeHeading(lines, i) {
            let t = trimJS(line.text)
            out.append(ReflowedBlock(
                kind: .heading,
                text: normalizeSpaces(t),
                page: line.page,
                level: inferHeadingLevel(t)
            ))
            i += 1
            continue
        }

        if isListItemStart(line.text) {
            var body = stripListMarker(line.text)
            let page = line.page
            var k = i + 1
            while k < lines.count && !isBlankLine(lines[k].text) && !isListItemStart(lines[k].text) &&
                !isPageNumberLine(lines[k].text) {
                if endsWithSentencePunct(body) {
                    break
                }
                body = joinLine(body, lines[k].text)
                k += 1
            }
            out.append(ReflowedBlock(
                kind: .listItem,
                text: normalizeSpaces(body),
                page: page,
                level: 0
            ))
            i = k
            continue
        }

        var body = line.text
        let page = line.page
        var k = i + 1
        while k < lines.count {
            let cur = lines[k]
            if isBlankLine(cur.text) {
                break
            }
            if isListItemStart(cur.text) {
                break
            }
            if isPageNumberLine(cur.text) {
                break
            }
            if inferHeadings && looksLikeHeading(lines, k) {
                break
            }
            body = joinLine(body, cur.text)
            k += 1
        }
        out.append(ReflowedBlock(
            kind: .paragraph,
            text: normalizeSpaces(body),
            page: page,
            level: 0
        ))
        i = k
    }

    return out
}

public func joinLine(_ left: String, _ right: String) -> String {
    let leftUnits = trimJSEndUnits(Array(left.utf16))
    let rightUnits = trimJSStartUnits(Array(right.utf16))
    if leftUnits.isEmpty {
        return stringFromUTF16(rightUnits)
    }
    if rightUnits.isEmpty {
        return stringFromUTF16(leftUnits)
    }

    let last = leftUnits[leftUnits.count - 1]
    let first = rightUnits[0]

    if isCjkUnit(last) || isCjkUnit(first) {
        return stringFromUTF16(leftUnits + rightUnits)
    }

    if last == 0x2D && isASCIILowercase(first) && leftUnits.count >= 2 && isASCIIAlpha(leftUnits[leftUnits.count - 2]) {
        return stringFromUTF16(Array(leftUnits.dropLast()) + rightUnits)
    }

    if last == 0x2D && isASCIIDigit(first) {
        return stringFromUTF16(leftUnits + rightUnits)
    }

    return stringFromUTF16(leftUnits + [0x20] + rightUnits)
}

private func trimJSStartUnits(_ units: [UInt16]) -> [UInt16] {
    var start = 0
    while start < units.count && isJSWhitespace(units[start]) { start += 1 }
    return Array(units[start...])
}

private func trimJSEndUnits(_ units: [UInt16]) -> [UInt16] {
    var end = units.count
    while end > 0 && isJSWhitespace(units[end - 1]) { end -= 1 }
    return Array(units[0..<end])
}

private func isASCIILowercase(_ unit: UInt16) -> Bool {
    unit >= 0x61 && unit <= 0x7A
}

private func isASCIIUppercase(_ unit: UInt16) -> Bool {
    unit >= 0x41 && unit <= 0x5A
}

private func isASCIIAlpha(_ unit: UInt16) -> Bool {
    isASCIILowercase(unit) || isASCIIUppercase(unit)
}

private func isASCIIDigit(_ unit: UInt16) -> Bool {
    unit >= 0x30 && unit <= 0x39
}

public func isCjkChar(_ ch: String) -> Bool {
    guard let unit = ch.utf16.first else {
        return false
    }
    return isCjkUnit(unit)
}

public func normalizeSpaces(_ text: String) -> String {
    let units = Array(text.utf16)
    var out: [UInt16] = []
    var pendingSpace = false
    for unit in units {
        if unit == 0x20 || unit == 0x09 {
            pendingSpace = true
            continue
        }
        if pendingSpace && !out.isEmpty {
            out.append(0x20)
        }
        pendingSpace = false
        out.append(unit)
    }
    return stringFromUTF16(out)
}

public func collapseInnerSpaces(_ text: String) -> String {
    let units = Array(text.utf16)
    var out: [UInt16] = []
    var i = 0
    while i < units.count {
        let ch = units[i]
        if ch != 0x20 {
            out.append(ch)
            i += 1
            continue
        }
        var j = i + 1
        while j < units.count && units[j] == 0x20 {
            j += 1
        }
        let next: UInt16? = j < units.count ? units[j] : nil
        if let prev = out.last, let next, isCjkUnit(prev), isCjkUnit(next) {
            i = j
            continue
        }
        if out.last == 0x20 {
            i += 1
            continue
        }
        out.append(0x20)
        i += 1
    }
    return trimJS(stringFromUTF16(out))
}

public func splitLines(_ text: String) -> [String] {
    let units = Array(text.utf16)
    var out: [String] = []
    var current: [UInt16] = []
    var i = 0
    while i < units.count {
        let unit = units[i]
        if unit == 0x0D {
            if i + 1 < units.count && units[i + 1] == 0x0A {
                i += 2
            } else {
                i += 1
            }
            out.append(stringFromUTF16(current))
            current.removeAll(keepingCapacity: true)
            continue
        }
        if unit == 0x0A {
            out.append(stringFromUTF16(current))
            current.removeAll(keepingCapacity: true)
            i += 1
            continue
        }
        current.append(unit)
        i += 1
    }
    out.append(stringFromUTF16(current))
    return out
}
