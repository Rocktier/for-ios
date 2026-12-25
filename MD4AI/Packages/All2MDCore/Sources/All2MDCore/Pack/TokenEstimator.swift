import Foundation

public struct TokenEstimate: Codable, Equatable, Sendable {
    public var tokens: Int
    public var isApproximate: Bool

    public init(tokens: Int, isApproximate: Bool = true) {
        self.tokens = tokens
        self.isApproximate = isApproximate
    }

    public var display: String {
        "~\(tokens) approx tokens"
    }
}

private func isCjkScalar(_ v: UInt32) -> Bool {
    (v >= 0x4E00 && v <= 0x9FFF) || (v >= 0x3400 && v <= 0x4DBF) ||
        (v >= 0xF900 && v <= 0xFAFF) || (v >= 0x3040 && v <= 0x30FF) ||
        (v >= 0xAC00 && v <= 0xD7AF) || (v >= 0x3000 && v <= 0x303F)
}

/// Approximate tokenizer: one token per CJK scalar, one token per 4 non-whitespace Latin characters.
/// Deliberately labelled approximate; never present as an exact model tokenizer count.
public func estimateTokens(_ text: String) -> TokenEstimate {
    var cjk = 0
    var latin = 0
    for scalar in text.unicodeScalars {
        let v = scalar.value
        if isCjkScalar(v) {
            cjk += 1
        } else if CharacterSet.whitespacesAndNewlines.contains(scalar) {
            continue
        } else {
            latin += 1
        }
    }
    return TokenEstimate(tokens: cjk + (latin + 3) / 4, isApproximate: true)
}
