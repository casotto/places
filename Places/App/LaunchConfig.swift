import CoreLocation
import Foundation

/// Launch arguments, for UI tests and for reproducing a state by hand.
/// iOS puts `-name value` pairs into UserDefaults for that launch only.
///
///     -uiTestReset YES            throwaway cache and settings, no location prompt
///     -noSeed YES                 start with no lists (proves that a pull works)
///     -syncBaseURL <url>          sync from this server instead of the saved one
///     -syncForceOffline YES       every sync fails as "unreachable", no network touched
///     -userLocation <lat,lon>     stand in for GPS
///     -disableAnimations YES
struct LaunchConfig {
    var uiTestReset = false
    var noSeed = false
    var syncBaseURL: String?
    var forceOffline = false
    var userLocation: CLLocationCoordinate2D?
    var disableAnimations = false

    static let current = LaunchConfig(defaults: .standard)

    init() {}

    init(defaults: UserDefaults) {
        uiTestReset = defaults.bool(forKey: "uiTestReset")
        noSeed = defaults.bool(forKey: "noSeed")
        syncBaseURL = defaults.string(forKey: "syncBaseURL")
        forceOffline = defaults.bool(forKey: "syncForceOffline")
        userLocation = defaults.string(forKey: "userLocation").flatMap(Geo.coordinate(from:))
        disableAnimations = defaults.bool(forKey: "disableAnimations")
    }
}
