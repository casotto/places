import CoreLocation

/// A pin as the map draws it. Plain values, so the map view can compare old and new.
struct MapPin: Identifiable, Equatable {
    var id: String
    var latitude: Double
    var longitude: Double
    /// The stop number of a route, or nil for a plain dot.
    var badge: String?
    var colorHex: String
    var name: String
    var isSelected: Bool

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

/// The line of a route list, through its stops in order.
struct MapRoute: Identifiable, Equatable {
    var id: String
    var colorHex: String
    var points: [[Double]]

    var coordinates: [CLLocationCoordinate2D] {
        points.map { CLLocationCoordinate2D(latitude: $0[0], longitude: $0[1]) }
    }
}

enum MapStyle {
    /// OpenFreeMap: free vector tiles from OpenStreetMap data, no key.
    static func url(dark: Bool) -> URL {
        URL(string: "https://tiles.openfreemap.org/styles/\(dark ? "dark" : "liberty")")!
    }
}
