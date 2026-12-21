import CoreLocation
import Foundation

enum Geo {
    /// Great-circle distance in metres.
    static func distance(from a: CLLocationCoordinate2D, to b: CLLocationCoordinate2D) -> Double {
        let radius = 6_371_000.0
        let dLat = (b.latitude - a.latitude) * .pi / 180
        let dLon = (b.longitude - a.longitude) * .pi / 180
        let lat1 = a.latitude * .pi / 180
        let lat2 = b.latitude * .pi / 180
        let h = sin(dLat / 2) * sin(dLat / 2) + cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * radius * asin(min(1, sqrt(h)))
    }

    /// "120 m", "1.4 km": short enough for a list row.
    static func format(metres: Double) -> String {
        if metres < 950 {
            let rounded = max(10, (metres / 10).rounded() * 10)
            return "\(Int(rounded)) m"
        }
        return "\((metres / 1000).formatted(.number.precision(.fractionLength(1)))) km"
    }

    /// Parses "40.7527,-73.9772" (the `-userLocation` launch argument).
    static func coordinate(from text: String) -> CLLocationCoordinate2D? {
        let parts = text.split(separator: ",").map { Double($0.trimmingCharacters(in: .whitespaces)) }
        guard parts.count == 2, let lat = parts[0], let lon = parts[1],
              (-90...90).contains(lat), (-180...180).contains(lon) else { return nil }
        return CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }
}

extension Place {
    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }
}
