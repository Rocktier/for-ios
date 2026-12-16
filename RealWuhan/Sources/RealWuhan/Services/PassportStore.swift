import Foundation
import Combine

/// Local, on-device visited-place tracking for the Wuhan Passport.
///
/// Stores a set of place IDs plus optional stamp dates in `UserDefaults`.
/// Nothing leaves the device: no account, no network, no tracking.
@MainActor
final class PassportStore: ObservableObject {
    static let shared = PassportStore()

    @Published private(set) var visitedIds: Set<String> = []
    @Published private(set) var stampDates: [String: Date] = [:]

    private let defaults: UserDefaults
    private let idsKey = "realwuhan.passport.visitedPlaceIds"
    private let datesKey = "realwuhan.passport.stampDates"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        load()
    }

    var count: Int { visitedIds.count }

    func isVisited(_ placeId: String) -> Bool {
        visitedIds.contains(placeId)
    }

    func stampDate(for placeId: String) -> Date? {
        stampDates[placeId]
    }

    /// Returns true when the place was newly stamped.
    @discardableResult
    func markVisited(_ placeId: String, on date: Date = Date()) -> Bool {
        guard !placeId.isEmpty, !visitedIds.contains(placeId) else { return false }
        visitedIds.insert(placeId)
        stampDates[placeId] = date
        save()
        return true
    }

    func removeVisited(_ placeId: String) {
        guard visitedIds.remove(placeId) != nil else { return }
        stampDates.removeValue(forKey: placeId)
        save()
    }

    /// Stamps an unvisited place or removes an existing stamp.
    /// Returns the resulting visited state.
    @discardableResult
    func toggle(_ placeId: String, on date: Date = Date()) -> Bool {
        if visitedIds.contains(placeId) {
            removeVisited(placeId)
            return false
        }
        markVisited(placeId, on: date)
        return true
    }

    func reset() {
        visitedIds = []
        stampDates = [:]
        save()
    }

    private func save() {
        defaults.set(Array(visitedIds).sorted(), forKey: idsKey)
        if let data = try? JSONEncoder().encode(stampDates) {
            defaults.set(data, forKey: datesKey)
        }
    }

    private func load() {
        visitedIds = Set(defaults.stringArray(forKey: idsKey) ?? [])
        if let data = defaults.data(forKey: datesKey),
           let decoded = try? JSONDecoder().decode([String: Date].self, from: data) {
            stampDates = decoded
        } else {
            stampDates = [:]
        }
    }
}
