import Foundation
import DeeplogCore

/// 会话记录导出为 CSV（RFC-4180：逗号 / 引号 / 换行一律转义）。
public enum CSVExporter {
    public static func export(
        sessions: [PracticeSession],
        projects: [Project],
        at now: Date
    ) -> String {
        let names = Dictionary(uniqueKeysWithValues: projects.map { ($0.id, $0.title) })
        var lines = ["project,startedAt,endedAt,hours,focus,note"]
        let iso = ISO8601DateFormatter()
        for s in sessions {
            let hours = TimerEngine.totalSeconds(of: s, at: now) / 3600
            let name = escape(names[s.projectId] ?? "")
            let focus = escape(s.focus ?? "")
            let note = escape(s.note ?? "")
            let ended = s.endedAt.map { iso.string(from: $0) } ?? ""
            lines.append(
                "\(name),\(iso.string(from: s.startedAt)),\(ended),\(String(format: "%.2f", hours)),\(focus),\(note)"
            )
        }
        return lines.joined(separator: "\n")
    }

    /// RFC-4180：含逗号、引号或换行的字段整体用引号包裹，内部引号加倍。
    private static func escape(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") {
            return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return value
    }
}
