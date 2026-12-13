import Foundation

/// Display units follow the system locale. The bundled content is metric, so
/// this only converts at the edge; stored data stays unchanged.
enum UnitFormatter {
    static var prefersImperial: Bool {
        Locale.current.measurementSystem == .us
    }

    static func distance(meters: Double) -> String {
        distance(meters: meters, imperial: prefersImperial)
    }

    static func distance(meters: Double, imperial: Bool) -> String {
        if imperial {
            let feet = meters * 3.280_84
            if feet < 1_000 {
                return "\(Int(feet.rounded())) ft"
            }
            return String(format: "%.1f mi", meters / 1_609.344)
        }
        if meters < 1_000 {
            return "\(Int(meters.rounded())) m"
        }
        return String(format: "%.1f km", meters / 1_000)
    }

    /// The weather data ships both scales, e.g. "10°C - 25°C (50°F - 77°F)".
    /// Show the reader's scale first without touching the bundled text.
    static func temperatureRange(_ raw: String) -> String {
        temperatureRange(raw, imperial: prefersImperial)
    }

    static func temperatureRange(_ raw: String, imperial: Bool) -> String {
        let pattern = #"(\d+)\s*°C\s*-\s*(\d+)\s*°C\s*\((\d+)\s*°F\s*-\s*(\d+)\s*°F\)"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: raw, range: NSRange(raw.startIndex..., in: raw)),
              match.numberOfRanges == 5
        else { return raw }

        func group(_ index: Int) -> String? {
            guard let range = Range(match.range(at: index), in: raw) else { return nil }
            return String(raw[range])
        }
        guard let cLow = group(1), let cHigh = group(2),
              let fLow = group(3), let fHigh = group(4) else { return raw }

        if imperial {
            return "\(fLow)°F - \(fHigh)°F (\(cLow)°C - \(cHigh)°C)"
        }
        return "\(cLow)°C - \(cHigh)°C (\(fLow)°F - \(fHigh)°F)"
    }
}
