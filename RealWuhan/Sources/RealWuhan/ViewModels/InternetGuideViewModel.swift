import Foundation

@MainActor
final class InternetGuideViewModel: ObservableObject {
    @Published var sections: [InternetGuideSection] = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    func load() {
        isLoading = true
        errorMessage = nil
        guard let url = Bundle.main.url(forResource: "internet-guide", withExtension: "json", subdirectory: "content/v2026.08.08") else {
            errorMessage = "Internet guide not available."
            isLoading = false
            return
        }
        do {
            let data = try Data(contentsOf: url)
            let decoded = try JSONDecoder().decode(InternetGuideData.self, from: data)
            sections = decoded.sections
        } catch {
            errorMessage = "Could not load internet guide."
            sections = []
        }
        isLoading = false
    }
}