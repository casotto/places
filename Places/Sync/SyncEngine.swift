import Foundation

/// Pulls the tower's lists into the cache. Read-only: the phone never writes to
/// the tower, so there is no outbox. An actor, so two passes cannot interleave
/// their writes to the cache.
actor SyncEngine {
    struct Outcome: Equatable {
        /// True when a list was added, replaced or removed, or a photo arrived.
        var changed = false
        /// Lists the tower offered that the app could not read; the saved copy stays.
        var skipped: [String] = []
        /// Photos that could not be downloaded this time; the next pass retries them.
        var missingPhotos = 0
    }

    private let cache: ListCache

    init(cache: ListCache) {
        self.cache = cache
    }

    /// One pass. Throws when the tower cannot be reached or answers badly; whatever
    /// was saved before that point stays saved, and a later pass picks up the rest.
    func run(api: ListsAPI, now: Date = .now) async throws -> Outcome {
        let remote = try await api.index()
        var state = cache.loadState()
        let plan = SyncPlan.make(remote: remote, saved: state.versions)
        var outcome = Outcome()

        for id in plan.fetch {
            let data = try await api.list(id: id)
            guard let list = try? PlaceList.decode(data, expectedID: id) else {
                outcome.skipped.append(id)
                continue
            }
            try cache.store(listData: data, id: id)
            // The version of what was actually received, in case the list changed
            // between the index and this request.
            state.versions[id] = ListCache.version(of: data)
            let wanted = Dictionary(list.places.compactMap(\.photo).map { ($0.file, $0.sha) }) { first, _ in first }
            state.photos[id] = (state.photos[id] ?? [:]).filter { wanted[$0.key] == $0.value }
            cache.prunePhotos(listID: id, keeping: Set(wanted.keys))
            try cache.save(state)
            outcome.changed = true
            try await fetchPhotos(of: list, api: api, state: &state, outcome: &outcome)
        }

        for id in plan.unchanged {
            guard let list = cache.loadLists().first(where: { $0.id == id }) else {
                // Saved state names a list whose file is gone or unreadable: fetch it next pass.
                state.versions[id] = nil
                continue
            }
            try await fetchPhotos(of: list, api: api, state: &state, outcome: &outcome)
        }

        for id in plan.remove {
            cache.remove(listID: id)
            state.versions[id] = nil
            state.photos[id] = nil
            outcome.changed = true
        }

        state.lastSyncedAt = now
        try cache.save(state)
        return outcome
    }

    /// A photo that fails does not fail the list: the place shows without it, and
    /// the next pass asks again because the saved hash is still missing.
    private func fetchPhotos(
        of list: PlaceList, api: ListsAPI, state: inout ListCache.State, outcome: inout Outcome
    ) async throws {
        for photo in SyncPlan.photosToFetch(for: list, saved: state.photos[list.id] ?? [:]) {
            do {
                let data = try await api.image(listID: list.id, file: photo.file)
                guard ListCache.version(of: data) == photo.sha else {
                    outcome.missingPhotos += 1
                    continue
                }
                try cache.store(photo: data, listID: list.id, file: photo.file)
                state.photos[list.id, default: [:]][photo.file] = photo.sha
                try cache.save(state)
                outcome.changed = true
            } catch is CancellationError {
                throw CancellationError()
            } catch let error as SyncError where error.isOffline {
                throw error
            } catch {
                outcome.missingPhotos += 1
            }
        }
    }
}
