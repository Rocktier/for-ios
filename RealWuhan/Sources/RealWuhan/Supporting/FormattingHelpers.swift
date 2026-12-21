import Foundation
import SwiftUI

enum FormattingHelpers {
    static func shortDateString(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter.string(from: date)
    }

    /// "2026-11-04" → "Nov 4, 2026". Returns nil for anything unparseable so the
    /// caller can fall back to the article's updated date.
    static func shortDateString(fromISODate raw: String) -> String? {
        let parser = DateFormatter()
        parser.locale = Locale(identifier: "en_US_POSIX")
        parser.dateFormat = "yyyy-MM-dd"
        guard let date = parser.date(from: raw) else { return nil }
        return shortDateString(from: date)
    }

    static func shortenedIfNeeded(_ string: String, maxLength: Int = 160) -> String {
        guard string.count > maxLength else { return string }
        let trimmed = string.prefix(maxLength - 1).trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed + "..."
    }

    /// 统一的外链离线闸门：飞行模式下拦下 markdown/设置页外链并给提示，
    /// 在线时交还系统处理。调用方通过 `.environment(\.openURL, ...)` 注入。
    enum OfflineOpenURLDecision: Equatable {
        case block
        case passThrough
    }

    @MainActor
    static func offlineOpenURLDecision(
        isOffline: Bool,
        onBlocked: @MainActor () -> Void
    ) -> OfflineOpenURLDecision {
        if isOffline {
            onBlocked()
            return .block
        }
        return .passThrough
    }

    @MainActor
    static func offlineOpenURLAction(
        isOffline: Bool,
        onBlocked: @escaping @MainActor () -> Void
    ) -> OpenURLAction {
        OpenURLAction { _ in
            switch offlineOpenURLDecision(isOffline: isOffline, onBlocked: onBlocked) {
            case .block:
                return .handled
            case .passThrough:
                return .systemAction
            }
        }
    }

    static func renderedBodyText(_ markdown: String) -> Text {
        if let attributed = try? AttributedString(markdown: markdown) {
            return Text(attributed)
        }
        return Text(bodyText(from: markdown))
    }

    private static func bodyText(from markdown: String) -> String {
        let lines = markdown.split(separator: "\n", omittingEmptySubsequences: false)
        var paragraphs: [String] = []
        var current: [String] = []

        func flush() {
            let text = current.joined(separator: " ")
            if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                paragraphs.append(text)
            }
            current = []
        }

        for rawLine in lines {
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            let isBullet = trimmed.count > 2 && (trimmed.hasPrefix("- ") || trimmed.hasPrefix("* "))
            let isNumbered = trimmed.count > 2 && trimmed.range(of: #"^\d+\.\s"#, options: .regularExpression) != nil

            if trimmed.isEmpty {
                flush()
                continue
            }

            if isBullet || isNumbered {
                let marker = isBullet ? "•" : "1."
                let content = trimmed
                    .replacingOccurrences(of: #"^[-*]\s+"#, with: "", options: .regularExpression)
                    .replacingOccurrences(of: #"^\d+\.\s+"#, with: "", options: .regularExpression)
                current.append("\(marker) \(content)")
                continue
            }

            current.append(trimmed)
        }

        flush()
        return paragraphs.joined(separator: "\n\n")
    }
}
