import Foundation

struct Trip: Codable, Identifiable, Equatable {
    let id: String
    var name: String
    var startDate: Date
    var endDate: Date
    var days: [TripDay]

    static func empty() -> Trip {
        Trip(
            id: UUID().uuidString,
            name: "",
            startDate: Date(),
            endDate: Date().addingTimeInterval(86400),
            days: []
        )
    }
}

struct TripDay: Codable, Identifiable, Equatable {
    let id: String
    var date: Date
    var items: [TripItem]
}

struct TripItem: Codable, Identifiable, Equatable {
    let id: String
    var placeId: String
    var title: String
    var note: String
    var order: Int
}