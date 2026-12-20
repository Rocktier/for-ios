import Foundation

@MainActor
final class PhrasebookViewModel: ObservableObject {
    @Published var categories: [PhraseCategory] = []
    @Published var phrases: [Phrase] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var selectedCategoryId: String?

    /// 和打车卡、SOS 卡共用同一个发音器：静音拨片下的修复只写在一处。
    private let speaker = SpeechSpeaker()

    var filteredPhrases: [Phrase] {
        guard let catId = selectedCategoryId else { return phrases }
        return phrases.filter { $0.category == catId }
    }

    var selectedCategory: PhraseCategory? {
        guard let id = selectedCategoryId else { return nil }
        return categories.first { $0.id == id }
    }

    func load() {
        isLoading = true
        errorMessage = nil
        guard let url = ContentClient.shared.latestBundledContentURL(for: "phrases") else {
            errorMessage = "Phrasebook not available."
            isLoading = false
            return
        }
        do {
            let data = try Data(contentsOf: url)
            let decoded = try JSONDecoder().decode(PhrasebookData.self, from: data)
            categories = decoded.categories
            phrases = decoded.phrases
        } catch {
            errorMessage = "Could not load phrasebook."
            categories = []
            phrases = []
        }
        isLoading = false
    }

    func speak(_ phrase: Phrase) {
        speaker.speak(phrase.chinese, language: "zh-CN")
    }
}