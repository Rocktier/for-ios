import Foundation
import SwiftUI

@MainActor
final class MetroViewModel: ObservableObject {
    @Published var lines: [MetroLine] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var searchQuery = ""
    @Published var selectedLineId: String?

    var selectedLine: MetroLine? {
        guard let id = selectedLineId else { return nil }
        return lines.first { $0.id == id }
    }

    var filteredLines: [MetroLine] {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return lines }
        return lines.compactMap { line in
            let matchingStations = line.stations.filter {
                $0.name.lowercased().contains(query) ||
                $0.nameZh.contains(query)
            }
            guard !matchingStations.isEmpty else { return nil }
            return MetroLine(
                id: line.id,
                name: line.name,
                nameZh: line.nameZh,
                colorHex: line.colorHex,
                stations: matchingStations
            )
        }
    }

    var hasSearchText: Bool {
        !searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func load() {
        isLoading = true
        errorMessage = nil
        guard let url = Bundle.main.url(forResource: "metro", withExtension: "json", subdirectory: "content/v2026.08.08") else {
            errorMessage = "Metro data not available."
            isLoading = false
            return
        }
        do {
            let data = try Data(contentsOf: url)
            let decoded = try JSONDecoder().decode(MetroData.self, from: data)
            lines = decoded.lines
        } catch {
            errorMessage = "Could not load metro information."
            lines = []
        }
        isLoading = false
    }
}