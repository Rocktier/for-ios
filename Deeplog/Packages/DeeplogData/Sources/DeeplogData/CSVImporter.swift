import Foundation
import DeeplogCore

/// 外部 CSV 导入（1.4 迁移）：只认两种明确的表头，不做猜测。
///
/// - **Toggl**：`Project, Description, Start date, Start time, End date, End time, Duration, Tags`
/// - **通用/iHour 类**：`Date, Project, Duration, Note`（列名大小写与顺序不敏感）
/// - **Deeplog 自己导出的 CSV**：`project,startedAt,endedAt,hours,focus,note`
///   （导出文件必须能原样导回，否则「先导出再换机」这条路断在半截）
///
/// 解析失败的行不进结果，只记数量——迁移工具装作「全都导入了」比漏数据更坏。
/// 项目不在这里创建：调用方按 `projectTitle` 去重后建项目，再落会话。
public struct CSVImportRow: Sendable, Equatable {
    public let projectTitle: String
    public let startedAt: Date
    public let durationSeconds: TimeInterval
    public let note: String?

    public init(projectTitle: String, startedAt: Date, durationSeconds: TimeInterval, note: String?) {
        self.projectTitle = projectTitle
        self.startedAt = startedAt
        self.durationSeconds = durationSeconds
        self.note = note
    }
}

public struct CSVImportResult: Sendable, Equatable {
    public let rows: [CSVImportRow]
    /// 表头认得出、但这一行读不出日期/时长的行数。
    public let skippedRows: Int

    public init(rows: [CSVImportRow], skippedRows: Int) {
        self.rows = rows
        self.skippedRows = skippedRows
    }

    public var isEmpty: Bool { rows.isEmpty }
}

public enum CSVImportError: LocalizedError, Equatable {
    case emptyFile
    case unrecognizedFormat

    public var errorDescription: String? {
        switch self {
        case .emptyFile:
            return String(localized: "This file has no rows.")
        case .unrecognizedFormat:
            return String(
                localized: "Unrecognized CSV columns. Supported: Toggl export, or Date / Project / Duration columns."
            )
        }
    }
}

public enum CSVImporter {
    /// 支持的日期写法，按顺序尝试。这里**不做 dd/MM 与 MM/dd 的猜测**：
    /// 猜错会把 3 月 4 日导成 4 月 3 日，而且用户很难发现。斜杠格式按美式读。
    private static let dateFormats = ["yyyy-MM-dd", "yyyy/MM/dd", "MM/dd/yyyy"]
    private static let timeFormats = ["HH:mm:ss", "HH:mm"]

    public static func parse(
        _ text: String,
        now: Date = Date(),
        calendar: Calendar = .current
    ) throws -> CSVImportResult {
        let table = parseCSV(text)
        guard let header = table.first, header.contains(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty })
        else { throw CSVImportError.emptyFile }

        let keys = header.map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        func column(_ names: [String]) -> Int? {
            names.compactMap { keys.firstIndex(of: $0) }.first
        }

        let projectIndex = column(["project", "项目"])
        let dateIndex = column(["start date", "startedat", "date", "日期"])
        let durationIndex = column(["duration", "时长"]) ?? column(["hours"])
        let noteIndex = column(["description", "note", "备注", "tags"])
        let timeIndex = column(["start time"])

        guard let projectIndex, let dateIndex, let durationIndex else {
            throw CSVImportError.unrecognizedFormat
        }

        var rows: [CSVImportRow] = []
        var skipped = 0
        for line in table.dropFirst() {
            func value(_ index: Int) -> String {
                index < line.count ? line[index].trimmingCharacters(in: .whitespaces) : ""
            }

            let title = value(projectIndex)
            guard !title.isEmpty else { skipped += 1; continue }

            let dateText = value(dateIndex)
            let timeText = timeIndex.map { value($0) } ?? ""
            guard let startedAt = parseDate(dateText, time: timeText, calendar: calendar) else {
                skipped += 1
                continue
            }

            let durationText = value(durationIndex)
            // `hours` 列是我们自己的导出格式，单位是小时；其它格式按 parseDuration 的约定读。
            let secondsFromHours = keys[durationIndex] == "hours" ? Double(durationText).map { $0 * 3600 } : nil
            guard let seconds = secondsFromHours ?? parseDuration(durationText), seconds > 0 else {
                skipped += 1
                continue
            }

            let note = noteIndex.map { value($0) }
            rows.append(
                CSVImportRow(
                    projectTitle: title,
                    startedAt: startedAt,
                    durationSeconds: seconds,
                    note: (note?.isEmpty ?? true) ? nil : note
                )
            )
        }
        return CSVImportResult(rows: rows, skippedRows: skipped)
    }

    // MARK: - 字段解析

    /// 时长：`H:MM:SS` / `HH:MM:SS` 按冒号读；两段（`1:30`）按 **H:MM** 读，
    /// 三段以下不猜秒；纯数字按**分钟**读
    /// （iHour 一类工具导出的就是分钟）。负数与 0 视为无效。
    public static func parseDuration(_ text: String) -> TimeInterval? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.contains(":") {
            let parts = trimmed.split(separator: ":").map { Int($0) ?? -1 }
            guard !parts.contains(-1) else { return nil }
            switch parts.count {
            case 3: return TimeInterval(parts[0] * 3600 + parts[1] * 60 + parts[2])
            case 2: return TimeInterval(parts[0] * 3600 + parts[1] * 60)  // H:MM
            default: return nil
            }
        }
        guard let minutes = Double(trimmed), minutes > 0 else { return nil }
        return minutes * 60
    }

    static func parseDate(_ date: String, time: String, calendar: Calendar) -> Date? {
        // 我们自己的导出用 ISO 8601 全量时间戳（带 Z）；先按它读，别落到下面的本地格式猜测。
        if time.isEmpty, date.contains("T") {
            let iso = ISO8601DateFormatter()
            if let parsed = iso.date(from: date) { return parsed }
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = calendar.timeZone

        // 没有时间列：落到当天零点（时区按传入 calendar）。
        if time.isEmpty {
            for dateFormat in dateFormats {
                formatter.dateFormat = dateFormat
                if let parsed = formatter.date(from: date) { return parsed }
            }
            return nil
        }
        // 有时间列但读不出来时**不能退回当天零点**：那等于把 21:40 的练习静默记成 00:00。
        for dateFormat in dateFormats {
            for timeFormat in timeFormats {
                formatter.dateFormat = "\(dateFormat) \(timeFormat)"
                if let parsed = formatter.date(from: "\(date) \(time)") { return parsed }
            }
        }
        return nil
    }

    // MARK: - RFC 4180 读取

    /// 逐字符状态机：支持引号包裹、引号内换行、`""` 转义、CRLF。
    /// 不按行 split——备注里带换行的导出是常态（我们自己的 CSVExporter 就允许）。
    static func parseCSV(_ text: String) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var inQuotes = false
        var iterator = text.makeIterator()
        var pending: Character?

        func finishField() {
            row.append(field)
            field = ""
        }
        func finishRow() {
            finishField()
            if !(row.count == 1 && row[0].isEmpty) {
                rows.append(row)
            }
            row = []
        }

        while true {
            let character: Character
            if let buffered = pending {
                character = buffered
                pending = nil
            } else if let next = iterator.next() {
                character = next
            } else {
                break
            }

            if inQuotes {
                if character == "\"" {
                    // 看下一个字符是不是转义引号
                    if let next = iterator.next() {
                        if next == "\"" {
                            field.append("\"")
                        } else {
                            inQuotes = false
                            pending = next
                        }
                    } else {
                        inQuotes = false
                    }
                } else {
                    field.append(character)
                }
                continue
            }

            switch character {
            case "\"":
                inQuotes = true
            case ",":
                finishField()
            case "\r":
                // CRLF 交给 \n 收行；单独的 \r 也当行尾
                if let next = iterator.next() {
                    if next == "\n" {
                        finishRow()
                    } else {
                        finishRow()
                        pending = next
                    }
                } else {
                    finishRow()
                }
            case "\n":
                finishRow()
            default:
                field.append(character)
            }
        }

        if !field.isEmpty || !row.isEmpty {
            finishRow()
        }
        return rows
    }
}
