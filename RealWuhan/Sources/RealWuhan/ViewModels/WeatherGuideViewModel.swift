import Foundation

@MainActor
final class WeatherGuideViewModel: ObservableObject {
    @Published var seasons: [SeasonInfo] = []
    @Published var generalTips: [String] = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    func load() {
        isLoading = true
        errorMessage = nil
        guard let url = Bundle.main.url(forResource: "weather-guide", withExtension: "json", subdirectory: "content/v2026.08.08") else {
            errorMessage = "Weather guide not available."
            isLoading = false
            return
        }
        do {
            let data = try Data(contentsOf: url)
            let decoded = try JSONDecoder().decode(WeatherGuideData.self, from: data)
            seasons = decoded.seasons
            generalTips = decoded.generalTips
        } catch {
            errorMessage = "Could not load weather guide."
            seasons = []
            generalTips = []
        }
        isLoading = false
    }
}