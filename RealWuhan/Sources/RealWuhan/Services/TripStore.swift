import Foundation

@MainActor
final class TripStore: ObservableObject {
    static let shared = TripStore()
    @Published private(set) var trips: [Trip] = []

    private let defaults = UserDefaults.standard
    private let key = "trip_plans"

    private init() {
        #if DEBUG
        // UI tests share one simulator container, so whatever an earlier test stored
        // would leak into the next one; ask for a clean slate explicitly.
        if ProcessInfo.processInfo.arguments.contains("-UITestResetStore") {
            defaults.removeObject(forKey: key)
        }
        #endif
        load()
    }

    func save(_ trip: Trip) {
        if let index = trips.firstIndex(where: { $0.id == trip.id }) {
            trips[index] = trip
        } else {
            trips.append(trip)
        }
        persist()
    }

    func delete(_ id: String) {
        trips.removeAll { $0.id == id }
        persist()
    }

    var isEmpty: Bool { trips.isEmpty }
    var totalCount: Int { trips.count }

    /// Test hook: drops in-memory state and reloads from UserDefaults.
    func reloadForTesting() {
        load()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(trips) {
            defaults.set(data, forKey: key)
        }
    }

    private func load() {
        guard let data = defaults.data(forKey: key),
              let decoded = try? JSONDecoder().decode([Trip].self, from: data) else {
            trips = []
            return
        }
        trips = decoded
    }
}