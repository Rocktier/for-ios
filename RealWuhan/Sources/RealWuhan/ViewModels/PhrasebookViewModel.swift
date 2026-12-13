import Foundation
import AVFoundation

@MainActor
final class PhrasebookViewModel: ObservableObject {
    @Published var categories: [PhraseCategory] = []
    @Published var phrases: [Phrase] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var selectedCategoryId: String?

    private let synthesizer = AVSpeechSynthesizer()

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
        guard let url = Bundle.main.url(forResource: "phrases", withExtension: "json", subdirectory: "content/v2026.08.08") else {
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
        let utterance = AVSpeechUtterance(string: phrase.chinese)
        utterance.voice = AVSpeechSynthesisVoice(language: "zh-CN")
        utterance.rate = 0.45
        synthesizer.speak(utterance)
    }
}