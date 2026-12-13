import Foundation

struct FoodSection: Codable, Identifiable, Equatable {
    let id: String
    let title: String
    let icon: String
    let items: [FoodItem]
}

struct FoodItem: Codable, Identifiable, Equatable {
    let id: String
    let title: String
    let subtitle: String?
    let body: String
    let tips: [String]?
    let priceRange: String?
    let spiceLevel: String?
}

struct FoodGuideData: Codable {
    let sections: [FoodSection]
}