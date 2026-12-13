import Foundation

/// A ready-made itinerary that a first-time visitor can import in one tap.
/// Every place id comes from `content/v2026.08.08/places.json`, so the added
/// items resolve to the same detail screens and offline map pins as manual adds.
struct TripTemplate: Identifiable, Equatable {
    struct Stop: Equatable {
        let placeId: String
        let title: String
    }

    let id: String
    let name: String
    let subtitle: String
    let days: [[Stop]]

    static let all: [TripTemplate] = [
        TripTemplate(
            id: "classic-3-days",
            name: "Classic Wuhan · 3 Days",
            subtitle: "Old town, museums and the riverside, in walking order.",
            days: [
                [
                    Stop(placeId: "place-yellow-crane-tower", title: "Yellow Crane Tower"),
                    Stop(placeId: "place-hubu-alley", title: "Hubu Alley"),
                    Stop(placeId: "place-tanhualin", title: "Tanhualin"),
                ],
                [
                    Stop(placeId: "place-hubei-museum", title: "Hubei Provincial Museum"),
                    Stop(placeId: "place-east-lake", title: "East Lake"),
                    Stop(placeId: "place-wuhan-university", title: "Wuhan University"),
                ],
                [
                    Stop(placeId: "place-jianghan-road", title: "Jianghan Road Pedestrian Street"),
                    Stop(placeId: "place-hankou-bund", title: "Hankou Bund"),
                    Stop(placeId: "place-lihuangpi-road", title: "Lihuangpi Road"),
                ],
            ]
        ),
        TripTemplate(
            id: "layover-48h",
            name: "48-Hour Layover",
            subtitle: "Two days, two districts, no wasted crossings.",
            days: [
                [
                    Stop(placeId: "place-yellow-crane-tower", title: "Yellow Crane Tower"),
                    Stop(placeId: "place-hubu-alley", title: "Hubu Alley"),
                    Stop(placeId: "place-qingchuan-pavilion", title: "Qingchuan Pavilion"),
                ],
                [
                    Stop(placeId: "place-hubei-museum", title: "Hubei Provincial Museum"),
                    Stop(placeId: "place-east-lake", title: "East Lake"),
                ],
            ]
        ),
    ]
}
