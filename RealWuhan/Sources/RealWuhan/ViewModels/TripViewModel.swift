import Foundation
import Combine
import CoreLocation

@MainActor
final class TripViewModel: ObservableObject {
    @Published var trips: [Trip] = []
    @Published var showingNewTrip = false

    private let store = TripStore.shared
    private var storeSubscription: AnyCancellable?

    init() {
        // Plan and place detail each own a view model; mirroring the store keeps a
        // write in one visible to the other, and stops a stale copy from saving
        // over (or resurrecting) a trip that was changed elsewhere.
        storeSubscription = store.$trips.sink { [weak self] trips in
            self?.trips = trips
        }
    }

    var isEmpty: Bool { trips.isEmpty }
    var totalCount: Int { trips.count }

    func loadTrips() {
        #if DEBUG
        if Self.seedTripForScreenshot {
            seedScreenshotTrip()
            return
        }
        #endif
        trips = store.trips
    }

    #if DEBUG
    /// Debug-only screenshot hook. Compiled out of the App Store build.
    private static var seedTripForScreenshot: Bool {
        ProcessInfo.processInfo.arguments.contains("-UITestSeedTrip")
    }

    private func seedScreenshotTrip() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let day1 = TripDay(
            id: "shot-day-1",
            date: today,
            items: [
                TripItem(id: "shot-1", placeId: "", title: "Yellow Crane Tower", note: "", order: 0),
                TripItem(id: "shot-2", placeId: "", title: "Hubu Alley breakfast", note: "", order: 1),
                TripItem(id: "shot-3", placeId: "", title: "Yangtze riverside walk", note: "", order: 2),
            ]
        )
        let day2 = TripDay(
            id: "shot-day-2",
            date: calendar.date(byAdding: .day, value: 1, to: today) ?? today,
            items: [
                TripItem(id: "shot-4", placeId: "", title: "Hubei Provincial Museum", note: "", order: 0),
                TripItem(id: "shot-5", placeId: "", title: "East Lake", note: "", order: 1),
            ]
        )
        trips = [Trip(
            id: "shot-trip",
            name: "3 Days in Wuhan",
            startDate: today,
            endDate: calendar.date(byAdding: .day, value: 2, to: today) ?? today,
            days: [day1, day2]
        )]
    }
    #endif

    func createTrip(name: String, startDate: Date, endDate: Date) {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let days = generateDays(from: startDate, to: endDate)
        let trip = Trip(
            id: UUID().uuidString,
            name: trimmedName,
            startDate: startDate,
            endDate: endDate,
            days: days
        )
        store.save(trip)
        trips = store.trips
    }

    /// Import a preset route. Days start today so the trip is usable
    /// immediately; the traveller can rename or move days afterwards.
    @discardableResult
    func createTrip(from template: TripTemplate) -> Trip {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: Date())
        let end = calendar.date(byAdding: .day, value: max(template.days.count - 1, 0), to: start) ?? start
        let days = generateDays(from: start, to: end).enumerated().map { index, day in
            TripDay(
                id: day.id,
                date: day.date,
                items: template.days[index].enumerated().map { order, stop in
                    TripItem(
                        id: UUID().uuidString,
                        placeId: stop.placeId,
                        title: stop.title,
                        note: "",
                        order: order
                    )
                }
            )
        }
        let trip = Trip(
            id: UUID().uuidString,
            name: template.name,
            startDate: start,
            endDate: end,
            days: days
        )
        store.save(trip)
        trips = store.trips
        return trip
    }

    func deleteTrip(_ id: String) {
        store.delete(id)
        trips = store.trips
    }

    func addPlaceToDay(tripId: String, dayId: String, placeId: String, title: String) {
        guard let tripIndex = trips.firstIndex(where: { $0.id == tripId }),
              let dayIndex = trips[tripIndex].days.firstIndex(where: { $0.id == dayId }) else { return }
        let item = TripItem(
            id: UUID().uuidString,
            placeId: placeId,
            title: title,
            note: "",
            order: trips[tripIndex].days[dayIndex].items.count
        )
        trips[tripIndex].days[dayIndex].items.append(item)
        store.save(trips[tripIndex])
    }

    func removeItemFromDay(tripId: String, dayId: String, itemId: String) {
        guard let tripIndex = trips.firstIndex(where: { $0.id == tripId }),
              let dayIndex = trips[tripIndex].days.firstIndex(where: { $0.id == dayId }) else { return }
        trips[tripIndex].days[dayIndex].items.removeAll { $0.id == itemId }
        store.save(trips[tripIndex])
    }

    /// Undo for a single removed stop. The item keeps its id and original
    /// position; orders are renumbered so a stop added after the removal can
    /// never collide with the restored one.
    func restoreItem(tripId: String, dayId: String, item: TripItem) {
        guard let tripIndex = trips.firstIndex(where: { $0.id == tripId }),
              let dayIndex = trips[tripIndex].days.firstIndex(where: { $0.id == dayId }) else { return }
        var items = trips[tripIndex].days[dayIndex].items
        guard !items.contains(where: { $0.id == item.id }) else { return }
        if let insertIndex = items.firstIndex(where: { $0.order > item.order }) {
            items.insert(item, at: insertIndex)
        } else {
            items.append(item)
        }
        for index in items.indices {
            items[index].order = index
        }
        trips[tripIndex].days[dayIndex].items = items
        store.save(trips[tripIndex])
    }

    func updateTripName(tripId: String, name: String) {
        guard let index = trips.firstIndex(where: { $0.id == tripId }) else { return }
        trips[index].name = name
        store.save(trips[index])
    }

    func updateItemNote(tripId: String, dayId: String, itemId: String, note: String) {
        guard let tripIndex = trips.firstIndex(where: { $0.id == tripId }),
              let dayIndex = trips[tripIndex].days.firstIndex(where: { $0.id == dayId }),
              let itemIndex = trips[tripIndex].days[dayIndex].items.firstIndex(where: { $0.id == itemId }) else { return }
        trips[tripIndex].days[dayIndex].items[itemIndex].note = note
        store.save(trips[tripIndex])
    }

    func moveItem(tripId: String, dayId: String, itemId: String, delta: Int) {
        guard let tripIndex = trips.firstIndex(where: { $0.id == tripId }),
              let dayIndex = trips[tripIndex].days.firstIndex(where: { $0.id == dayId }) else { return }
        var sorted = trips[tripIndex].days[dayIndex].items.sorted { $0.order < $1.order }
        guard let currentIndex = sorted.firstIndex(where: { $0.id == itemId }) else { return }
        let targetIndex = max(0, min(sorted.count - 1, currentIndex + delta))
        guard targetIndex != currentIndex else { return }
        let item = sorted.remove(at: currentIndex)
        sorted.insert(item, at: targetIndex)
        for idx in sorted.indices { sorted[idx].order = idx }
        trips[tripIndex].days[dayIndex].items = sorted
        store.save(trips[tripIndex])
    }

    /// 离线贪心最近邻路径优化（固定首站不动，依次选择离当前站直线距离最近的下一站），
    /// 返回优化前的站点顺序以便一键 Undo。
    @discardableResult
    func optimizeDayOrder(tripId: String, dayId: String, places: [Place]) -> [TripItem]? {
        guard let tripIndex = trips.firstIndex(where: { $0.id == tripId }),
              let dayIndex = trips[tripIndex].days.firstIndex(where: { $0.id == dayId }) else { return nil }
        let original = trips[tripIndex].days[dayIndex].items.sorted { $0.order < $1.order }
        guard original.count >= 3 else { return nil }

        let placeById = Dictionary(uniqueKeysWithValues: places.map { ($0.id, $0) })
        var remaining = Array(original.dropFirst())
        var ordered: [TripItem] = [original[0]]

        while !remaining.isEmpty {
            if let currentCoord = placeById[ordered.last!.placeId]?.coordinate {
                let current = CLLocationCoordinate2D(latitude: currentCoord.latitude, longitude: currentCoord.longitude)
                if let bestIdx = remaining.indices.min(by: { a, b in
                    let da = placeById[remaining[a].placeId]?.coordinate.map {
                        OfflineBearing.straightLineMeters(from: current, to: CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude))
                    } ?? .greatestFiniteMagnitude
                    let db = placeById[remaining[b].placeId]?.coordinate.map {
                        OfflineBearing.straightLineMeters(from: current, to: CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude))
                    } ?? .greatestFiniteMagnitude
                    return da < db
                }) {
                    ordered.append(remaining.remove(at: bestIdx))
                    continue
                }
            }
            ordered.append(remaining.removeFirst())
        }

        for idx in ordered.indices { ordered[idx].order = idx }
        guard ordered.map(\.id) != original.map(\.id) else { return nil }
        trips[tripIndex].days[dayIndex].items = ordered
        store.save(trips[tripIndex])
        return original
    }

    func restoreDayOrder(tripId: String, dayId: String, items: [TripItem]) {
        guard let tripIndex = trips.firstIndex(where: { $0.id == tripId }),
              let dayIndex = trips[tripIndex].days.firstIndex(where: { $0.id == dayId }) else { return }
        var restored = items
        for idx in restored.indices { restored[idx].order = idx }
        trips[tripIndex].days[dayIndex].items = restored
        store.save(trips[tripIndex])
    }

    func trip(by id: String) -> Trip? {
        trips.first { $0.id == id }
    }

    private func generateDays(from start: Date, to end: Date) -> [TripDay] {
        let calendar = Calendar.current
        var days: [TripDay] = []
        var current = calendar.startOfDay(for: start)
        let endDay = calendar.startOfDay(for: end)
        while current <= endDay {
            days.append(TripDay(id: UUID().uuidString, date: current, items: []))
            current = calendar.date(byAdding: .day, value: 1, to: current) ?? current
        }
        return days
    }
}