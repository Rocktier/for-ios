import Foundation

/// Shared JSON coding for bundled content and cached files.
///
/// The content pipeline emits ISO 8601 timestamps with fractional seconds
/// (`2026-08-08T04:22:09.815Z`), while some fixtures omit them. The built-in
/// `.iso8601` strategy accepts only the plain shape, so a single millisecond
/// timestamp used to fail the whole document and leave every list empty.
/// Accept both shapes here so decoding never depends on formatter luck.
enum ContentCoding {
    static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let raw = try container.decode(String.self)

            if let date = try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(raw) {
                return date
            }
            if let date = try? Date.ISO8601FormatStyle().parse(raw) {
                return date
            }
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unsupported ISO 8601 date: \(raw)"
            )
        }
        return decoder
    }

    static func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }
}
