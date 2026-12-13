import Foundation
import Network
import Observation

/// Shared reachability flag for offline-aware actions. The guide itself is
/// fully offline; only external links (realwuhan.com / Apple Maps) need this.
@MainActor
@Observable
final class NetworkStatus {
    static let shared = NetworkStatus()

    private(set) var isOffline = false
    private let monitor = NWPathMonitor()

    private init() {
        monitor.pathUpdateHandler = { [weak self] path in
            Task { @MainActor in
                self?.isOffline = (path.status != .satisfied)
            }
        }
        monitor.start(queue: DispatchQueue(label: "realwuhan.network", qos: .utility))
    }
}
