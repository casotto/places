import Foundation

/// One list of places, as the tower serves it (`GET /lists/<id>.json`, schema 1).
/// The format is documented in `placelist.py` of the tower's `projects/places`.
struct PlaceList: Codable, Identifiable, Equatable {
    static let schemaVersion = 1
    static let maxPlaces = 2000

    enum Kind: String, Codable {
        /// An ordered walk: every place has an `order`, and the app draws the line.
        case route
        /// Pins without an order.
        case area
    }

    var schema: Int
    var id: String
    var title: String
    var subtitle: String?
    var kind: Kind
    var accent: String
    var credit: String?
    var stats: [String: Double]?
    var categories: [PlaceCategory]?
    var places: [Place]

    /// Places in walking order for a route, as written for an area.
    var orderedPlaces: [Place] {
        guard kind == .route else { return places }
        return places.sorted { ($0.order ?? .max) < ($1.order ?? .max) }
    }

    func category(_ id: String?) -> PlaceCategory? {
        guard let id else { return nil }
        return categories?.first { $0.id == id }
    }

    /// The badge colour of a place: its category's colour, else the list's accent.
    func colorHex(for place: Place) -> String {
        category(place.category)?.color ?? accent
    }

    /// "13 stops · 2.5 mi · 2 h" for a route, "38 places" for an area.
    var summaryLine: String {
        var parts = [kind == .route ? "\(places.count) stops" : "\(places.count) places"]
        if let miles = stats?["miles"] { parts.append("\(miles.formatted(.number.precision(.fractionLength(0...1)))) mi") }
        if let hours = stats?["hours"] { parts.append("\(hours.formatted(.number.precision(.fractionLength(0...1)))) h") }
        return parts.joined(separator: " · ")
    }
}

struct PlaceCategory: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var color: String
}

struct Place: Codable, Identifiable, Equatable {
    struct Photo: Codable, Equatable {
        var file: String
        var sha: String
    }

    struct Section: Codable, Equatable {
        var title: String
        var text: String
    }

    struct Hours: Codable, Equatable {
        /// 1 = Monday … 7 = Sunday.
        var day: Int
        var open: String
        var close: String
    }

    var id: String
    var order: Int?
    var name: String
    var lat: Double
    var lon: Double
    var address: String?
    var blurb: String?
    var note: String?
    var category: String?
    var mapsQuery: String?
    var photo: Photo?
    var sections: [Section]?
    var hours: [Hours]?
}

/// One entry of the server's index (`GET /lists`).
struct ListSummary: Codable, Equatable {
    var id: String
    var title: String
    var version: String
}

enum PlaceListError: Error, Equatable {
    case notJSON
    case unsupportedSchema(Int)
    case invalid(String)
}

extension PlaceList {
    /// Decodes and checks a list document. The tower validates too, but a list also
    /// arrives over the LAN, so the app checks everything it later relies on.
    static func decode(_ data: Data, expectedID: String? = nil) throws -> PlaceList {
        let list: PlaceList
        do {
            list = try JSONDecoder().decode(PlaceList.self, from: data)
        } catch {
            if let probe = try? JSONDecoder().decode(SchemaProbe.self, from: data), probe.schema != schemaVersion {
                throw PlaceListError.unsupportedSchema(probe.schema)
            }
            throw PlaceListError.notJSON
        }
        guard list.schema == schemaVersion else { throw PlaceListError.unsupportedSchema(list.schema) }
        guard Slug.isValid(list.id) else { throw PlaceListError.invalid("list id") }
        if let expectedID, list.id != expectedID { throw PlaceListError.invalid("list id does not match") }
        guard !list.places.isEmpty, list.places.count <= maxPlaces else { throw PlaceListError.invalid("place count") }
        var seen = Set<String>()
        for place in list.places {
            guard Slug.isValid(place.id), seen.insert(place.id).inserted else {
                throw PlaceListError.invalid("place id \(place.id)")
            }
            guard (-90...90).contains(place.lat), (-180...180).contains(place.lon) else {
                throw PlaceListError.invalid("coordinates of \(place.id)")
            }
            if let photo = place.photo, !Slug.isImageName(photo.file) {
                throw PlaceListError.invalid("photo name of \(place.id)")
            }
            if list.kind == .route, place.order == nil {
                throw PlaceListError.invalid("order of \(place.id)")
            }
        }
        return list
    }

    private struct SchemaProbe: Decodable {
        var schema: Int
    }
}

/// The name rules the tower enforces, repeated here because names become file paths.
enum Slug {
    /// Lower-case letters, digits and inner dashes, at most 80 characters.
    static func isValid(_ value: String) -> Bool {
        value.wholeMatch(of: #/[a-z0-9]([a-z0-9-]{0,78}[a-z0-9])?/#) != nil
    }

    /// A plain image file name: one dot, no path separators.
    static func isImageName(_ value: String) -> Bool {
        value.wholeMatch(of: #/[a-z0-9][a-z0-9_-]{0,70}\.(jpg|jpeg|png|webp)/#) != nil
    }
}
