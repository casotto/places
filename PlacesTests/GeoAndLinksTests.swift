import CoreLocation
import Foundation
import Testing
@testable import Places

@Suite struct GeoAndLinksTests {
    private func place(_ id: String, lat: Double = 40.75, lon: Double = -73.98, query: String? = nil) -> Place {
        Place(id: id, order: nil, name: id, lat: lat, lon: lon, mapsQuery: query)
    }

    @Test func distanceBetweenTwoStops() {
        // Macy's to the Empire State Building: about 330 m.
        let metres = Geo.distance(
            from: CLLocationCoordinate2D(latitude: 40.75064, longitude: -73.98820),
            to: CLLocationCoordinate2D(latitude: 40.74844, longitude: -73.98565))
        #expect((300...360).contains(metres))
    }

    @Test(arguments: [(4.0, "10 m"), (124.0, "120 m"), (949.0, "950 m"), (1000.0, "1.0 km"), (2540.0, "2.5 km")])
    func distanceFormat(metres: Double, text: String) {
        #expect(Geo.format(metres: metres) == text)
    }

    @Test func coordinateArgument() {
        #expect(Geo.coordinate(from: "40.7527,-73.9772")?.longitude == -73.9772)
        #expect(Geo.coordinate(from: "40.7527, -73.9772")?.latitude == 40.7527)
        #expect(Geo.coordinate(from: "91,0") == nil)
        #expect(Geo.coordinate(from: "40.75") == nil)
        #expect(Geo.coordinate(from: "a,b") == nil)
    }

    @Test func searchUsesTheNameWhenThereIsOne() throws {
        let named = try #require(MapsLinks.search(place("a", query: "Macy's Herald Square, 151 W 34th St")))
        #expect(named.absoluteString.hasPrefix("https://www.google.com/maps/search/?api=1&query=Macy"))
        #expect(!named.absoluteString.contains(" "))
        let bare = try #require(MapsLinks.search(place("a")))
        #expect(bare.absoluteString.contains("query=40.75,-73.98"))
    }

    @Test func walkLinkGoesToTheCoordinates() throws {
        let url = try #require(MapsLinks.walk(to: place("a")))
        #expect(url.host() == "www.google.com")
        #expect(url.absoluteString.contains("destination=40.75,-73.98"))
        #expect(url.absoluteString.contains("travelmode=walking"))
    }

    @Test func thirteenStopsSplitIntoTwoLegsThatShareAStop() {
        let places = (1...13).map { place("p\($0)", lat: 40.0 + Double($0) / 1000) }
        let legs = MapsLinks.routeLegs(places)
        #expect(legs.map(\.firstStop) == [1, 10])
        #expect(legs.map(\.lastStop) == [10, 13])
        #expect(legs[0].url.absoluteString.contains("/40.001,-73.98/"))
        #expect(legs[1].url.absoluteString.contains("/maps/dir/40.01,-73.98/"))
        #expect(legs.allSatisfy { $0.url.host() == "www.google.com" })
    }

    @Test func shortRoutesAreOneLegAndOneStopIsNone() {
        #expect(MapsLinks.routeLegs((1...10).map { place("p\($0)") }).count == 1)
        #expect(MapsLinks.routeLegs([place("only")]).isEmpty)
    }

    @Test func hexColours() {
        #expect(HexColor.components("#c98500")?.red == 201.0 / 255)
        #expect(HexColor.components("gold") == nil)
        #expect(HexColor.components("#c9850") == nil)
        #expect(HexColor.components("#c98500\n") == nil)
    }

    @Test(arguments: [
        ("https://tower.example.ts.net:7523", true, true),
        ("https://tower.example.ts.net:7523/", true, true),
        ("http://192.168.1.10:7522", true, false),
        ("http://127.0.0.1:7522", true, false),
        ("http://localhost:7522", true, false),
        ("http://tower.example.ts.net:7522", false, false),
        ("http://999.1.1.1", false, false),
        ("http://8.8.8.8:7522", false, false),
        ("http://172.32.0.1", false, false),
        ("http://172.16.0.1", true, false),
        ("http://100.73.228.120:7522", true, false),
        ("http://100.128.0.1", false, false),
        ("ftp://192.168.1.10", false, false),
        ("https://user:pw@host", false, false),
        ("https://host/path", false, false),
        ("https://host?x=1", false, false),
        ("tower", false, false),
        ("", false, false),
    ])
    func serverAddressRules(text: String, accepted: Bool, encrypted: Bool) {
        let parsed = ServerURL.parse(text)
        #expect((parsed != nil) == accepted)
        if accepted { #expect(parsed?.isEncrypted == encrypted) }
    }
}

@Suite struct PhotoLoaderTests {
    @Test func seedPhotoLoadsDownsampled() throws {
        let seed = try #require(Bundle.main.url(forResource: "Seed", withExtension: nil))
        let url = seed.appendingPathComponent("nyc-christmas-lights/img/stop01.jpg")
        let image = try #require(PhotoLoader.image(at: url, maxPixelSize: 100))
        #expect(max(image.size.width, image.size.height) <= 100)
    }

    @Test func notAnImageGivesNothing() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).jpg")
        try Data("not an image".utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(PhotoLoader.image(at: url) == nil)
    }
}
