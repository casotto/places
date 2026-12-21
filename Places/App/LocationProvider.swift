import CoreLocation
import Observation

/// Where the phone is. The one source for both the dot on the map and the
/// distances in the list. The app asks for permission on its first launch.
@MainActor
@Observable
final class LocationProvider: NSObject, CLLocationManagerDelegate {
    private(set) var coordinate: CLLocationCoordinate2D?
    private(set) var isDenied = false

    @ObservationIgnored private let manager = CLLocationManager()
    @ObservationIgnored private let isFixed: Bool

    /// - Parameter fixed: a stand-in position (`-userLocation`); GPS is then never used.
    /// - Parameter enabled: false in UI tests without a stand-in, so no system prompt appears.
    init(fixed: CLLocationCoordinate2D?, enabled: Bool) {
        isFixed = fixed != nil || !enabled
        coordinate = fixed
        super.init()
        guard !isFixed else { return }
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        manager.distanceFilter = 15
        update(for: manager.authorizationStatus)
    }

    /// Asks for permission if it was never asked; starts updates once allowed.
    func request() {
        guard !isFixed else { return }
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        } else {
            update(for: manager.authorizationStatus)
        }
    }

    func pause() {
        guard !isFixed else { return }
        manager.stopUpdatingLocation()
    }

    func resume() {
        guard !isFixed else { return }
        update(for: manager.authorizationStatus)
    }

    private func update(for status: CLAuthorizationStatus) {
        switch status {
        case .authorizedWhenInUse, .authorizedAlways:
            isDenied = false
            manager.startUpdatingLocation()
        case .denied, .restricted:
            isDenied = true
            coordinate = nil
        default:
            isDenied = false
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in self.update(for: status) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last?.coordinate else { return }
        Task { @MainActor in self.coordinate = latest }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}
