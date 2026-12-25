import Foundation

public struct XmlAttr: Equatable, Sendable {
    public var name: String
    public var value: String

    public init(name: String, value: String) {
        self.name = name
        self.value = value
    }
}

public final class XmlNode: @unchecked Sendable {
    public var name: String
    public var attrs: [XmlAttr]
    public var children: [XmlNode]
    public var text: String

    public init(name: String, attrs: [XmlAttr] = [], children: [XmlNode] = [], text: String = "") {
        self.name = name
        self.attrs = attrs
        self.children = children
        self.text = text
    }
}

private struct TagScan {
    var name: String
    var attrs: [XmlAttr]
    var selfClosing: Bool
    var end: Int
}

private let xmlCommentOpen: [UInt16] = Array("<!--".utf16)
private let xmlCommentClose: [UInt16] = Array("-->".utf16)
private let xmlPiOpen: [UInt16] = Array("<?".utf16)
private let xmlPiClose: [UInt16] = Array("?>".utf16)
private let xmlCdataOpen: [UInt16] = Array("<![CDATA[".utf16)
private let xmlCdataClose: [UInt16] = Array("]]>".utf16)
private let xmlDeclOpen: [UInt16] = Array("<!".utf16)

public func parseXml(_ xml: String) -> XmlNode? {
    if xml.isEmpty {
        return nil
    }

    let units = Array(xml.utf16)
    let len = units.count
    var root: XmlNode? = nil
    var stack: [XmlNode] = []
    var pos = 0

    while pos < len {
        let lt = xmlFindUnit(units, 0x3C, from: pos)
        if lt < 0 {
            xmlAppendText(&stack, String(decoding: units[pos..<len], as: UTF16.self))
            break
        }
        if lt > pos {
            xmlAppendText(&stack, String(decoding: units[pos..<lt], as: UTF16.self))
        }

        if xmlMatchesAt(units, lt, xmlCommentOpen) {
            let end = xmlFindPattern(units, xmlCommentClose, from: lt + 4)
            pos = end < 0 ? len : end + 3
            continue
        }
        if xmlMatchesAt(units, lt, xmlPiOpen) {
            let end = xmlFindPattern(units, xmlPiClose, from: lt + 2)
            pos = end < 0 ? len : end + 2
            continue
        }
        if xmlMatchesAt(units, lt, xmlCdataOpen) {
            let end = xmlFindPattern(units, xmlCdataClose, from: lt + 9)
            let bodyStart = lt + 9
            let body = end < 0
                ? String(decoding: units[bodyStart..<len], as: UTF16.self)
                : String(decoding: units[bodyStart..<end], as: UTF16.self)
            xmlAppendRawText(&stack, body)
            pos = end < 0 ? len : end + 3
            continue
        }
        if xmlMatchesAt(units, lt, xmlDeclOpen) {
            let end = xmlFindUnit(units, 0x3E, from: lt + 2)
            pos = end < 0 ? len : end + 1
            continue
        }

        // Closing tags pop by name. A mismatched close unwinds to the nearest same-named
        // ancestor (recovering an unclosed tag); an unknown name is ignored rather than popping.
        if lt + 1 < len && units[lt + 1] == 0x2F {
            let end = xmlFindUnit(units, 0x3E, from: lt)
            if end < 0 {
                break
            }
            let closeName = xmlLiteJSTrim(String(decoding: units[(lt + 2)..<end], as: UTF16.self))
            xmlPopTo(&stack, closeName)
            pos = end + 1
            continue
        }

        let scan = xmlScanStartTag(units, lt)
        if scan.end < 0 || scan.name.isEmpty {
            break
        }
        let node = XmlNode(name: scan.name, attrs: scan.attrs, children: [], text: "")
        if !stack.isEmpty {
            stack[stack.count - 1].children.append(node)
        } else if root == nil {
            root = node
        }
        if !scan.selfClosing {
            stack.append(node)
        }
        pos = scan.end
    }

    return root
}

private func xmlScanStartTag(_ units: [UInt16], _ start: Int) -> TagScan {
    let len = units.count
    var p = start + 1

    let nameStart = p
    while p < len {
        let ch = units[p]
        if xmlIsTagSpace(ch) || ch == 0x3E || ch == 0x2F {
            break
        }
        p += 1
    }
    let name = String(decoding: units[nameStart..<p], as: UTF16.self)

    var attrs: [XmlAttr] = []
    var selfClosing = false

    while p < len {
        while p < len && xmlIsTagSpace(units[p]) {
            p += 1
        }
        if p >= len {
            break
        }
        let lead = units[p]
        if lead == 0x3E {
            p += 1
            break
        }
        if lead == 0x2F {
            selfClosing = true
            p += 1
            continue
        }

        let attrStart = p
        while p < len {
            let ch = units[p]
            if ch == 0x3D || xmlIsTagSpace(ch) || ch == 0x3E || ch == 0x2F {
                break
            }
            p += 1
        }
        let attrName = String(decoding: units[attrStart..<p], as: UTF16.self)

        while p < len && xmlIsTagSpace(units[p]) {
            p += 1
        }
        var value = ""
        if p < len && units[p] == 0x3D {
            p += 1
            while p < len && xmlIsTagSpace(units[p]) {
                p += 1
            }
            if p < len {
                let quote = units[p]
                if quote == 0x22 || quote == 0x27 {
                    p += 1
                    let vStart = p
                    while p < len && units[p] != quote {
                        p += 1
                    }
                    value = decodeEntities(String(decoding: units[vStart..<p], as: UTF16.self))
                    if p < len {
                        p += 1
                    }
                } else {
                    let vStart = p
                    while p < len && !xmlIsTagSpace(units[p]) && units[p] != 0x3E {
                        p += 1
                    }
                    value = decodeEntities(String(decoding: units[vStart..<p], as: UTF16.self))
                }
            }
        }
        if !attrName.isEmpty {
            attrs.append(XmlAttr(name: attrName, value: value))
        }
    }

    return TagScan(name: name, attrs: attrs, selfClosing: selfClosing, end: p)
}

private func xmlPopTo(_ stack: inout [XmlNode], _ name: String) {
    if name.isEmpty {
        return
    }
    var i = stack.count - 1
    while i >= 0 {
        if stack[i].name == name {
            while stack.count > i {
                stack.removeLast()
            }
            return
        }
        i -= 1
    }
}

private func xmlAppendText(_ stack: inout [XmlNode], _ raw: String) {
    if stack.isEmpty || raw.isEmpty {
        return
    }
    stack[stack.count - 1].text += decodeEntities(raw)
}

private func xmlAppendRawText(_ stack: inout [XmlNode], _ raw: String) {
    if stack.isEmpty || raw.isEmpty {
        return
    }
    stack[stack.count - 1].text += raw
}

private func xmlIsTagSpace(_ ch: UInt16) -> Bool {
    ch == 0x20 || ch == 0x09 || ch == 0x0A || ch == 0x0D
}

public func decodeEntities(_ text: String) -> String {
    let units = Array(text.utf16)
    let len = units.count
    var out: [UInt16] = []
    out.reserveCapacity(len)
    var i = 0

    while i < len {
        let amp = xmlFindUnit(units, 0x26, from: i)
        if amp < 0 {
            out.append(contentsOf: units[i..<len])
            break
        }
        if amp > i {
            out.append(contentsOf: units[i..<amp])
        }
        let semi = xmlFindUnit(units, 0x3B, from: amp + 1)
        if semi < 0 || semi - amp > 12 {
            out.append(0x26)
            i = amp + 1
            continue
        }
        let bodyUnits = Array(units[(amp + 1)..<semi])
        if let decoded = xmlDecodeOneEntity(bodyUnits) {
            out.append(contentsOf: decoded)
        } else {
            out.append(0x26)
            out.append(contentsOf: bodyUnits)
            out.append(0x3B)
        }
        i = semi + 1
    }
    return String(decoding: out, as: UTF16.self)
}

private func xmlDecodeOneEntity(_ bodyUnits: [UInt16]) -> [UInt16]? {
    let body = String(decoding: bodyUnits, as: UTF16.self)
    switch body {
    case "amp":
        return [0x26]
    case "lt":
        return [0x3C]
    case "gt":
        return [0x3E]
    case "quot":
        return [0x22]
    case "apos":
        return [0x27]
    case "nbsp":
        return [0x20]
    default:
        break
    }

    if bodyUnits.count > 1 && bodyUnits[0] == 0x23 {
        let isHex = bodyUnits[1] == 0x78 || bodyUnits[1] == 0x58
        let digitsUnits = Array(bodyUnits[(isHex ? 2 : 1)...])
        if digitsUnits.isEmpty {
            return nil
        }
        let digits = String(decoding: digitsUnits, as: UTF16.self)
        guard let parsed = xmlLiteJSParseInt(digits, radix: isHex ? 16 : 10) else {
            return nil
        }
        if !parsed.isFinite || parsed <= 0 || parsed > 0x10FFFF {
            return nil
        }
        let code = Int(parsed)
        if code <= 0xFFFF {
            return [UInt16(code)]
        }
        let v = code - 0x10000
        return [UInt16(0xD800 + (v >> 10)), UInt16(0xDC00 + (v & 0x3FF))]
    }

    return nil
}

public func firstChild(_ node: XmlNode?, _ name: String) -> XmlNode? {
    guard let node else {
        return nil
    }
    for child in node.children where child.name == name {
        return child
    }
    return nil
}

public func allChildren(_ node: XmlNode?, _ name: String) -> [XmlNode] {
    var out: [XmlNode] = []
    guard let node else {
        return out
    }
    for child in node.children where child.name == name {
        out.append(child)
    }
    return out
}

public func attrValue(_ node: XmlNode?, _ name: String) -> String {
    guard let node else {
        return ""
    }
    for attr in node.attrs where attr.name == name {
        return attr.value
    }
    return ""
}

public func hasAttr(_ node: XmlNode?, _ name: String) -> Bool {
    guard let node else {
        return false
    }
    for attr in node.attrs where attr.name == name {
        return true
    }
    return false
}

public func hasChild(_ node: XmlNode?, _ name: String) -> Bool {
    firstChild(node, name) != nil
}

public func deepText(_ node: XmlNode?) -> String {
    guard let node else {
        return ""
    }
    var out = node.text
    for child in node.children {
        out += deepText(child)
    }
    return out
}

public func findDescendant(_ node: XmlNode?, _ name: String) -> XmlNode? {
    guard let node else {
        return nil
    }
    var queue = node.children
    var head = 0
    while head < queue.count {
        let cur = queue[head]
        head += 1
        if cur.name == name {
            return cur
        }
        queue.append(contentsOf: cur.children)
    }
    return nil
}

private func xmlFindUnit(_ units: [UInt16], _ target: UInt16, from start: Int) -> Int {
    if start >= units.count {
        return -1
    }
    var i = max(start, 0)
    while i < units.count {
        if units[i] == target {
            return i
        }
        i += 1
    }
    return -1
}

private func xmlFindPattern(_ units: [UInt16], _ pattern: [UInt16], from start: Int) -> Int {
    guard !pattern.isEmpty else {
        return -1
    }
    var i = max(start, 0)
    while i + pattern.count <= units.count {
        var matched = true
        for k in 0..<pattern.count where units[i + k] != pattern[k] {
            matched = false
            break
        }
        if matched {
            return i
        }
        i += 1
    }
    return -1
}

private func xmlMatchesAt(_ units: [UInt16], _ index: Int, _ pattern: [UInt16]) -> Bool {
    if index < 0 || index + pattern.count > units.count {
        return false
    }
    for k in 0..<pattern.count where units[index + k] != pattern[k] {
        return false
    }
    return true
}

func xmlLiteIsJSWhitespace(_ scalar: Unicode.Scalar) -> Bool {
    switch scalar.value {
    case 0x0009...0x000D, 0x0020, 0x00A0, 0x1680, 0x2000...0x200A, 0x2028, 0x2029, 0x202F, 0x205F, 0x3000, 0xFEFF:
        return true
    default:
        return false
    }
}

func xmlLiteJSTrim(_ s: String) -> String {
    let scalars = Array(s.unicodeScalars)
    var start = 0
    var end = scalars.count
    while start < end && xmlLiteIsJSWhitespace(scalars[start]) {
        start += 1
    }
    while end > start && xmlLiteIsJSWhitespace(scalars[end - 1]) {
        end -= 1
    }
    if start == 0 && end == scalars.count {
        return s
    }
    var out = ""
    for i in start..<end {
        out.unicodeScalars.append(scalars[i])
    }
    return out
}

func xmlLiteJSParseInt(_ input: String, radix: Int) -> Double? {
    let scalars = Array(input.unicodeScalars)
    var idx = 0
    while idx < scalars.count && xmlLiteIsJSWhitespace(scalars[idx]) {
        idx += 1
    }
    var negative = false
    if idx < scalars.count {
        if scalars[idx] == "+" {
            idx += 1
        } else if scalars[idx] == "-" {
            negative = true
            idx += 1
        }
    }
    if radix == 16 && idx + 1 < scalars.count && scalars[idx] == "0" &&
        (scalars[idx + 1] == "x" || scalars[idx + 1] == "X") {
        idx += 2
    }
    let start = idx
    var value: Double = 0
    while idx < scalars.count {
        guard let digit = xmlLiteDigitValue(scalars[idx], radix: radix) else {
            break
        }
        value = value * Double(radix) + Double(digit)
        idx += 1
    }
    if idx == start {
        return nil
    }
    return negative ? -value : value
}

private func xmlLiteDigitValue(_ scalar: Unicode.Scalar, radix: Int) -> Int? {
    let v = scalar.value
    if v >= 48 && v <= 57 {
        let digit = Int(v) - 48
        return digit < radix ? digit : nil
    }
    if radix > 10 {
        if v >= 65 && v <= 90 {
            let digit = Int(v) - 55
            return digit < radix ? digit : nil
        }
        if v >= 97 && v <= 122 {
            let digit = Int(v) - 87
            return digit < radix ? digit : nil
        }
    }
    return nil
}
