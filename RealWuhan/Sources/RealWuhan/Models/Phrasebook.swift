import Foundation

struct Phrase: Codable, Identifiable, Equatable {
    let id: String
    let english: String
    let chinese: String
    let pinyin: String
    let category: String
}

struct PhrasebookData: Codable {
    let categories: [PhraseCategory]
    let phrases: [Phrase]
}

struct PhraseCategory: Codable, Identifiable, Equatable {
    let id: String
    let name: String
    let icon: String
}