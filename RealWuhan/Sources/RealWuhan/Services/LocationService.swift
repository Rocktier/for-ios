import Foundation
import CoreLocation

/// One-shot foreground location. The app only needs a single fix to compute
/// distance to each place and sort nearby first, so it never keeps the
/// continuous-update stream running.
@MainActor
final class LocationService: NSObject, ObservableObject {
    static let shared = LocationService()

    @Published var userLocation: CLLocation?
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published var isRequesting = false

    private let manager = CLLocationManager()
    private var didRequestFix = false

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

    /// Asks for a single fix. Safe to call repeatedly; an in-flight request is
    /// not duplicated, and a fix already received is not re-requested.
    func requestOneShotFix() {
        guard isAuthorized, userLocation == nil, !didRequestFix else { return }
        didRequestFix = true
        isRequesting = true
        manager.requestLocation()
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

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            // Allow a retry on the next visit; a transient failure should not
            // lock the feature out for the whole session.
            self.isRequesting = false
            self.didRequestFix = false
        }
    }
}
