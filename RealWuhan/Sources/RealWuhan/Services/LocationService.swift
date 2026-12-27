import Foundation
import CoreLocation

/// One-shot foreground location + on-demand foreground magnetometer heading.
/// Never starts continuous background GPS; explicit `refreshLocation()` lets
/// travellers re-fix after moving across Wuhan (with a 3s debounce).
@MainActor
final class LocationService: NSObject, ObservableObject {
    static let shared = LocationService()

    @Published var userLocation: CLLocation?
    @Published var headingDegrees: Double?
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published var isRequesting = false

    private let manager = CLLocationManager()
    private var didRequestFix = false
    private var lastRefreshDate: Date?
    private var headingConsumers = 0

    static let refreshDebounceInterval: TimeInterval = 3.0

    private override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        authorizationStatus = manager.authorizationStatus
    }

    func requestPermission() {
        guard authorizationStatus == .notDetermined else {
            requestOneShotFix()
            return
        }
        manager.requestWhenInUseAuthorization()
    }

    /// Asks for a single fix on initial visit.
    func requestOneShotFix() {
        guard isAuthorized, userLocation == nil, !didRequestFix else { return }
        didRequestFix = true
        isRequesting = true
        lastRefreshDate = Date()
        manager.requestLocation()
    }

    /// 显式刷新定位：机场落地定过一次位后进城 30km 再点 Recenter/Nearest 不再锁死旧坐标，
    /// 附带 3 秒防抖避免连点耗电。
    @discardableResult
    func refreshLocation(now: Date = Date()) -> Bool {
        guard isAuthorized else { return false }
        if isRequesting { return false }
        if let last = lastRefreshDate, now.timeIntervalSince(last) < Self.refreshDebounceInterval {
            return false
        }
        lastRefreshDate = now
        didRequestFix = true
        isRequesting = true
        manager.requestLocation()
        return true
    }

    /// 前台按需磁力计罗盘（引用计数，离开详情/地图立即停用省电）。
    func startHeading() {
        headingConsumers += 1
        guard headingConsumers == 1 else { return }
        #if os(iOS)
        guard CLLocationManager.headingAvailable() else { return }
        manager.headingFilter = 2
        manager.startUpdatingHeading()
        #endif
    }

    func stopHeading() {
        headingConsumers = max(0, headingConsumers - 1)
        guard headingConsumers == 0 else { return }
        #if os(iOS)
        manager.stopUpdatingHeading()
        #endif
        headingDegrees = nil
    }

    var isAuthorized: Bool {
        authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways
    }

    func distance(to place: Place) -> CLLocationDistance? {
        guard let userLocation, let coord = place.coordinate else { return nil }
        let placeLocation = CLLocation(latitude: coord.latitude, longitude: coord.longitude)
        return userLocation.distance(from: placeLocation)
    }
}

extension LocationService: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            self.authorizationStatus = status
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                self.requestOneShotFix()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let last = locations.last
        Task { @MainActor in
            self.userLocation = last
            self.isRequesting = false
        }
    }

    #if os(iOS)
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        let deg = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
        guard deg >= 0 else { return }
        Task { @MainActor in
            self.headingDegrees = deg
        }
    }
    #endif

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            self.isRequesting = false
            self.didRequestFix = false
        }
    }
}
