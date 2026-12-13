import Foundation

struct InternetGuideSection: Codable, Identifiable, Equatable {
    let id: String
    let title: String
    let icon: String
    let items: [GuideItem]
}

struct GuideItem: Codable, Identifiable, Equatable {
    let id: String
    let title: String
    let subtitle: String?
    let body: String
    let steps: [String]?
}

struct InternetGuideData: Codable {
    let sections: [InternetGuideSection]
}