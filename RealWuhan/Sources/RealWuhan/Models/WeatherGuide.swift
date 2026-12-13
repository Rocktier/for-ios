import Foundation

struct SeasonInfo: Codable, Identifiable, Equatable {
    let id: String
    let name: String
    let months: String
    let icon: String
    let temperatureRange: String
    let description: String
    let pros: [String]
    let cons: [String]
    let tips: [String]
    let clothingAdvice: String
    let specialEvents: [String]?
}

struct WeatherGuideData: Codable {
    let seasons: [SeasonInfo]
    let generalTips: [String]
}