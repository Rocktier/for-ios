import SwiftUI

/// Wuhan's three historic towns, used to group the Passport stamps.
///
/// The bundled place data stores modern districts (`Jianghan`, `Jiang'an`,
/// `Qiaokou`, `Wuchang`, `Hongshan`, `Hanyang`). Hankou is the historical
/// name for Jianghan + Jiang'an + Qiaokou; Hongshan sits on the Wuchang side
/// of the Yangtze, so it groups with Wuchang.
enum WuhanRegion: String, CaseIterable, Identifiable {
    case hankou
    case wuchang
    case hanyang

    var id: String { rawValue }

    init(district: String) {
        switch district.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "jianghan", "jiang'an", "jiangan", "qiaokou":
            self = .hankou
        case "hanyang":
            self = .hanyang
        default:
            // Wuchang, Hongshan and any unmapped south-bank district.
            self = .wuchang
        }
    }

    var title: String {
        switch self {
        case .hankou: return "Hankou"
        case .wuchang: return "Wuchang"
        case .hanyang: return "Hanyang"
        }
    }

    var zhName: String {
        switch self {
        case .hankou: return "汉口"
        case .wuchang: return "武昌"
        case .hanyang: return "汉阳"
        }
    }

    var blurb: String {
        switch self {
        case .hankou:
            return "Riverside concessions, old markets and the Jianghan Road bustle."
        case .wuchang:
            return "Yellow Crane Tower, university campuses and the East Lake shore."
        case .hanyang:
            return "The oldest town — temples, pavilions and industrial heritage."
        }
    }

    var color: Color {
        switch self {
        case .hankou: return DesignSystem.accent
        case .wuchang: return DesignSystem.river
        case .hanyang: return DesignSystem.warmAmber
        }
    }

    /// Fallback fact used on postcards when a place has no dedicated entry.
    var fact: String {
        switch self {
        case .hankou:
            return "Hankou is one of Wuhan's three historic towns; with Jianghan, Jiang'an and Qiaokou it forms the busy commercial side north of the Han River."
        case .wuchang:
            return "Wuchang, together with Hongshan, is Wuhan's university and cultural quarter — home to Wuhan University, the Yellow Crane Tower and the 1911 Revolution sites."
        case .hanyang:
            return "Hanyang is the oldest of Wuhan's three towns; it took its present name in the Sui dynasty, more than 1,400 years ago."
        }
    }
}

extension Place {
    /// Historic town the place belongs to.
    var wuhanRegion: WuhanRegion { WuhanRegion(district: district) }
}

/// Short, offline Wuhan facts for the postcard share card. Keyed by place id
/// where a place has a story worth telling; otherwise the region fallback is
/// used. No network lookup, no generated content — every string ships in-app.
enum WuhanFacts {
    private static let byPlaceId: [String: String] = [
        "place-yellow-crane-tower": "Yellow Crane Tower has overlooked the Yangtze since the Three Kingdoms era, when it was first built around AD 223; today's tower is a 1985 reconstruction.",
        "place-hubei-museum": "The Hubei Provincial Museum's bronze chime bells, buried with Marquis Yi of Zeng around 433 BC, are among the greatest finds of Chinese archaeology.",
        "place-east-lake": "East Lake is one of China's largest urban lakes, and its lakeside greenway runs for more than 100 km.",
        "place-wuhan-university": "Wuhan University's cherry blossom avenue blooms for roughly two weeks each March and draws visitors from across China.",
        "place-guiyuan-temple": "Guiyuan Temple's Arhat Hall holds 500 lacquered statues, each with its own expression.",
        "place-hankou-bund": "Hankou opened as a treaty port in 1861; most of the former concession buildings along the Bund date from the early 1900s.",
        "place-jianghan-road": "Jianghan Road's pedestrian street passes the Customs House of 1924, built when Hankou was one of China's busiest treaty ports.",
        "place-hubu-alley": "Hubu Alley is a Wuhan breakfast landmark — and hot dry noodles (热干面) are the city's morning staple.",
        "place-qingchuan-pavilion": "Qingchuan Pavilion on the Hanyang bank faces the Yellow Crane Tower across the Yangtze, the classic 'two towers' view.",
        "place-hanyang-iron-works-park": "Founded in 1890 by Zhang Zhidong, Hanyang Iron Works was China's first modern steelworks and closed in 1938.",
        "place-hanzheng-street": "Hanzheng Street was already a busy commercial street in the Ming dynasty, more than 500 years ago.",
        "place-wuhan-greenland-center": "At about 475 m, Wuhan Greenland Center is the tallest completed building in central China.",
    ]

    static func fact(for place: Place) -> String {
        if let fact = byPlaceId[place.id] { return fact }
        return place.wuhanRegion.fact
    }
}
