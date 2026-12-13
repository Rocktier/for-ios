import Foundation

/// Builds a shareable plain-text itinerary. Deliberately text rather than PDF:
/// the output pastes cleanly into WeChat, Notes, email or any chat app a
/// travel companion is likely to use.
enum TripExporter {
    static func markdown(for trip: Trip) -> String {
        var lines: [String] = []
        lines.append("# \(trip.name)")
        lines.append(dateRange(trip.startDate, trip.endDate))
        lines.append("")

        for (index, day) in trip.days.enumerated() {
            lines.append("## Day \(index + 1) · \(dayLabel(day.date))")
            let ordered = day.items.sorted { $0.order < $1.order }
            if ordered.isEmpty {
                lines.append("_Nothing planned yet._")
            } else {
                for (position, item) in ordered.enumerated() {
                    lines.append("\(position + 1). \(item.title)")
                    let note = item.note.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !note.isEmpty {
                        lines.append("   \(note)")
                    }
                }
            }
            lines.append("")
        }

        lines.append("---")
        lines.append("Planned with RealWuhan — an offline city companion.")
        return lines.joined(separator: "\n")
    }

    static func dateRange(_ start: Date, _ end: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "MMM d, yyyy"
        if Calendar.current.isDate(start, inSameDayAs: end) {
            return formatter.string(from: start)
        }
        return "\(formatter.string(from: start)) – \(formatter.string(from: end))"
    }

    private static func dayLabel(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEE, MMM d"
        return formatter.string(from: date)
    }
}
