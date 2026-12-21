import Foundation

/// Google Maps links, built by the app from a place's own fields. A list never
/// supplies a URL, so nothing the tower sends can make the app open another site.
///
/// The two formats follow the nyc-christmas-lights project's findings: a pin is
/// searched by name and address (so Google labels it), a route uses coordinates
/// (one waypoint Google cannot geocode would lose the whole route).
enum MapsLinks {
    /// Google's web app drops waypoints past about ten, so a longer walk is split.
    static let maxStopsPerLeg = 10

    struct Leg: Equatable, Identifiable {
        var firstStop: Int
        var lastStop: Int
        var url: URL
        var id: Int { firstStop }
    }

    /// Opens the place itself: its name and address when known, else its coordinates.
    static func search(_ place: Place) -> URL? {
        var components = URLComponents(string: "https://www.google.com/maps/search/")
        let query = place.mapsQuery.flatMap { $0.isEmpty ? nil : $0 } ?? coordinateText(place)
        components?.queryItems = [URLQueryItem(name: "api", value: "1"), URLQueryItem(name: "query", value: query)]
        return components?.url
    }

    /// Walking directions from where the phone is to the place.
    static func walk(to place: Place) -> URL? {
        var components = URLComponents(string: "https://www.google.com/maps/dir/")
        components?.queryItems = [
            URLQueryItem(name: "api", value: "1"),
            URLQueryItem(name: "destination", value: coordinateText(place)),
            URLQueryItem(name: "travelmode", value: "walking"),
        ]
        return components?.url
    }

    /// The whole walk as one or more legs. Each leg starts on the stop the one
    /// before ended on, so no stretch between two stops is lost.
    static func routeLegs(_ places: [Place]) -> [Leg] {
        guard places.count >= 2 else { return [] }
        var legs: [Leg] = []
        var start = 0
        while start < places.count - 1 {
            let end = min(start + maxStopsPerLeg - 1, places.count - 1)
            let path = places[start...end].map(coordinateText).joined(separator: "/")
            // The data segment selects walking.
            if let url = URL(string: "https://www.google.com/maps/dir/\(path)/data=!4m2!3m1!1s0x0:0x0!5m1!1e3") {
                legs.append(Leg(firstStop: start + 1, lastStop: end + 1, url: url))
            }
            start = end
        }
        return legs
    }

    private static func coordinateText(_ place: Place) -> String {
        "\(place.lat),\(place.lon)"
    }
}
