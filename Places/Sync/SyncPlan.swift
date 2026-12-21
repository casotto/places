import Foundation

/// What one sync pass has to do, worked out from the tower's index and what is
/// saved. Pure, so the rules are unit-tested without a network or a disk.
struct SyncPlan: Equatable {
    /// Lists that are new or whose version changed, in the index's order.
    var fetch: [String]
    /// Saved lists the tower no longer has.
    var remove: [String]
    /// Lists whose saved version is current (their photos may still be missing).
    var unchanged: [String]

    static func make(remote: [ListSummary], saved: [String: String]) -> SyncPlan {
        var fetch: [String] = []
        var unchanged: [String] = []
        var seen = Set<String>()
        for item in remote where Slug.isValid(item.id) && seen.insert(item.id).inserted {
            if saved[item.id] == item.version {
                unchanged.append(item.id)
            } else {
                fetch.append(item.id)
            }
        }
        let remove = saved.keys.filter { !seen.contains($0) }.sorted()
        return SyncPlan(fetch: fetch, remove: remove, unchanged: unchanged)
    }

    /// The photos of a list that are not saved yet, or saved with another hash.
    static func photosToFetch(for list: PlaceList, saved: [String: String]) -> [Place.Photo] {
        var seen = Set<String>()
        return list.places.compactMap(\.photo).filter { photo in
            seen.insert(photo.file).inserted && saved[photo.file] != photo.sha
        }
    }
}
