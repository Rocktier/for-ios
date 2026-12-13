import Foundation

@MainActor
final class FoodGuideViewModel: ObservableObject {
    @Published var sections: [FoodSection] = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    func load() {
        isLoading = true
        errorMessage = nil
        guard let url = Bundle.main.url(forResource: "food-guide", withExtension: "json", subdirectory: "content/v2026.08.08") else {
            errorMessage = "Food guide not available."
            isLoading = false
            return
        }
        do {
            let data = try Data(contentsOf: url)
            let decoded = try JSONDecoder().decode(FoodGuideData.self, from: data)
            sections = decoded.sections
        } catch {
            errorMessage = "Could not load food guide."
            sections = []
        }
        isLoading = false
    }
}