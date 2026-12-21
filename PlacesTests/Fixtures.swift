import Foundation
@testable import Places

enum Fixtures {
    /// A small valid route list as JSON. `places` are (id, order, photo sha or nil).
    static func listJSON(
        id: String = "walk", title: String = "A walk", kind: String = "route",
        places: [(String, Int, String?)] = [("a", 1, nil), ("b", 2, nil)], schema: Int = 1
    ) -> Data {
        let items = places.map { place -> [String: Any] in
            var item: [String: Any] = [
                "id": place.0, "order": place.1, "name": "Place \(place.0)",
                "lat": 40.75 + Double(place.1) * 0.001, "lon": -73.98,
            ]
            if let sha = place.2 { item["photo"] = ["file": "\(place.0).jpg", "sha": sha] }
            return item
        }
        let doc: [String: Any] = [
            "schema": schema, "id": id, "title": title, "kind": kind, "accent": "#c98500", "places": items,
        ]
        return try! JSONSerialization.data(withJSONObject: doc, options: [.sortedKeys])
    }

    static func temporaryCache() -> ListCache {
        ListCache(root: FileManager.default.temporaryDirectory
            .appendingPathComponent("places-tests-\(UUID().uuidString)"))
    }
}

/// Stands in for the tower: serves what the test put in, counts the requests.
actor FakeTower: ListsAPI {
    var lists: [String: Data] = [:]
    var images: [String: Data] = [:]
    var failure: SyncError?
    var failingImages = false
    private(set) var listRequests: [String] = []
    private(set) var imageRequests: [String] = []

    func set(list id: String, _ data: Data) { lists[id] = data }
    func remove(list id: String) { lists[id] = nil }
    func set(image key: String, _ data: Data) { images[key] = data }
    func fail(with error: SyncError?) { failure = error }
    func failImages(_ value: Bool) { failingImages = value }

    func index() async throws -> [ListSummary] {
        if let failure { throw failure }
        return lists.keys.sorted().map {
            ListSummary(id: $0, title: $0, version: ListCache.version(of: lists[$0]!))
        }
    }

    func list(id: String) async throws -> Data {
        if let failure { throw failure }
        listRequests.append(id)
        guard let data = lists[id] else { throw SyncError.http(404) }
        return data
    }

    func image(listID: String, file: String) async throws -> Data {
        if let failure { throw failure }
        imageRequests.append("\(listID)/\(file)")
        if failingImages { throw SyncError.http(500) }
        guard let data = images["\(listID)/\(file)"] else { throw SyncError.http(404) }
        return data
    }
}
