import SwiftUI

struct MetroLine: Codable, Identifiable, Equatable {
    let id: String
    let name: String
    let nameZh: String
    let colorHex: String
    let stations: [MetroStation]

    var color: Color {
        Color(hex: colorHex)
    }
}

struct MetroStation: Codable, Identifiable, Equatable {
    let id: String
    let name: String
    let nameZh: String
    let lines: [String]
    let isInterchange: Bool
    let landmarks: [String]
}

struct MetroData: Codable {
    let lines: [MetroLine]
}