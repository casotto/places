import Foundation
import Testing
@testable import Places

@Suite struct SyncPlanTests {
    private func summary(_ id: String, _ version: String) -> ListSummary {
        ListSummary(id: id, title: id, version: version)
    }

    @Test func newChangedUnchangedAndGone() {
        let plan = SyncPlan.make(
            remote: [summary("new", "1"), summary("changed", "2"), summary("same", "3")],
            saved: ["changed": "1", "same": "3", "gone": "9"])
        #expect(plan.fetch == ["new", "changed"])
        #expect(plan.unchanged == ["same"])
        #expect(plan.remove == ["gone"])
    }

    @Test func badAndRepeatedIdsAreIgnored() {
        let plan = SyncPlan.make(remote: [summary("../etc", "1"), summary("ok", "1"), summary("ok", "2")], saved: [:])
        #expect(plan.fetch == ["ok"])
        #expect(plan.remove.isEmpty)
    }

    @Test func onlyMissingOrChangedPhotosAreFetched() throws {
        let list = try PlaceList.decode(Fixtures.listJSON(places: [
            ("a", 1, "aaaaaaaaaaaaaaaa"), ("b", 2, "bbbbbbbbbbbbbbbb"), ("c", 3, "cccccccccccccccc"), ("d", 4, nil),
        ]))
        let photos = SyncPlan.photosToFetch(for: list, saved: ["a.jpg": "aaaaaaaaaaaaaaaa", "b.jpg": "old"])
        #expect(photos.map(\.file) == ["b.jpg", "c.jpg"])
    }
}

@Suite struct SyncEngineTests {
    @Test func pullSavesListsAndPhotos() async throws {
        let cache = Fixtures.temporaryCache()
        defer { cache.removeEverything() }
        let photo = Data("jpeg".utf8)
        let tower = FakeTower()
        await tower.set(list: "walk", Fixtures.listJSON(places: [("a", 1, ListCache.version(of: photo)), ("b", 2, nil)]))
        await tower.set(image: "walk/a.jpg", photo)

        let outcome = try await SyncEngine(cache: cache).run(api: tower)

        #expect(outcome.changed)
        #expect(outcome.missingPhotos == 0)
        let lists = cache.loadLists()
        #expect(lists.map(\.id) == ["walk"])
        #expect(cache.photoURL(listID: "walk", place: lists[0].places.first { $0.id == "a" }!) != nil)
        #expect(cache.loadState().lastSyncedAt != nil)
    }

    @Test func secondPassDownloadsNothing() async throws {
        let cache = Fixtures.temporaryCache()
        defer { cache.removeEverything() }
        let tower = FakeTower()
        await tower.set(list: "walk", Fixtures.listJSON())
        let engine = SyncEngine(cache: cache)
        _ = try await engine.run(api: tower)

        let outcome = try await engine.run(api: tower)

        #expect(!outcome.changed)
        #expect(await tower.listRequests == ["walk"])
    }

    @Test func changedListReplacesTheSavedOneAndDropsOldPhotos() async throws {
        let cache = Fixtures.temporaryCache()
        defer { cache.removeEverything() }
        let photo = Data("jpeg".utf8)
        let tower = FakeTower()
        await tower.set(list: "walk", Fixtures.listJSON(places: [("a", 1, ListCache.version(of: photo))]))
        await tower.set(image: "walk/a.jpg", photo)
        let engine = SyncEngine(cache: cache)
        _ = try await engine.run(api: tower)
        let old = cache.loadLists()[0].places[0]

        await tower.set(list: "walk", Fixtures.listJSON(title: "Renamed", places: [("z", 1, nil)]))
        let outcome = try await engine.run(api: tower)

        #expect(outcome.changed)
        #expect(cache.loadLists().first?.title == "Renamed")
        #expect(cache.photoURL(listID: "walk", place: old) == nil)
        #expect(cache.loadState().photos["walk"] == [:])
    }

    @Test func listGoneFromTheTowerIsRemoved() async throws {
        let cache = Fixtures.temporaryCache()
        defer { cache.removeEverything() }
        let tower = FakeTower()
        await tower.set(list: "walk", Fixtures.listJSON())
        await tower.set(list: "other", Fixtures.listJSON(id: "other"))
        let engine = SyncEngine(cache: cache)
        _ = try await engine.run(api: tower)

        await tower.remove(list: "other")
        let outcome = try await engine.run(api: tower)

        #expect(outcome.changed)
        #expect(cache.loadLists().map(\.id) == ["walk"])
        #expect(cache.loadState().versions.keys.sorted() == ["walk"])
    }

    @Test func offlineKeepsEverythingSaved() async throws {
        let cache = Fixtures.temporaryCache()
        defer { cache.removeEverything() }
        let tower = FakeTower()
        await tower.set(list: "walk", Fixtures.listJSON())
        let engine = SyncEngine(cache: cache)
        _ = try await engine.run(api: tower)
        let before = cache.loadState()

        await tower.fail(with: .unreachable)
        await #expect(throws: SyncError.unreachable) {
            try await engine.run(api: tower)
        }
        await #expect(throws: SyncError.forcedOffline) {
            try await engine.run(api: OfflineListsAPI())
        }

        #expect(cache.loadLists().map(\.id) == ["walk"])
        #expect(cache.loadState() == before)
    }

    @Test func unreadableListIsSkippedAndTheSavedCopyStays() async throws {
        let cache = Fixtures.temporaryCache()
        defer { cache.removeEverything() }
        let tower = FakeTower()
        await tower.set(list: "walk", Fixtures.listJSON(title: "Good"))
        let engine = SyncEngine(cache: cache)
        _ = try await engine.run(api: tower)

        await tower.set(list: "walk", Fixtures.listJSON(title: "Too new", schema: 2))
        let outcome = try await engine.run(api: tower)

        #expect(outcome.skipped == ["walk"])
        #expect(cache.loadLists().first?.title == "Good")
    }

    @Test func failedPhotoDoesNotFailTheListAndIsRetried() async throws {
        let cache = Fixtures.temporaryCache()
        defer { cache.removeEverything() }
        let photo = Data("jpeg".utf8)
        let tower = FakeTower()
        await tower.set(list: "walk", Fixtures.listJSON(places: [("a", 1, ListCache.version(of: photo))]))
        await tower.set(image: "walk/a.jpg", photo)
        await tower.failImages(true)
        let engine = SyncEngine(cache: cache)

        let first = try await engine.run(api: tower)
        #expect(first.missingPhotos == 1)
        let place = cache.loadLists()[0].places[0]
        #expect(cache.photoURL(listID: "walk", place: place) == nil)

        await tower.failImages(false)
        let second = try await engine.run(api: tower)
        #expect(second.missingPhotos == 0)
        #expect(second.changed)
        #expect(cache.photoURL(listID: "walk", place: place) != nil)
        #expect(await tower.listRequests == ["walk"])
    }

    @Test func photoWithTheWrongHashIsNotSaved() async throws {
        let cache = Fixtures.temporaryCache()
        defer { cache.removeEverything() }
        let tower = FakeTower()
        await tower.set(list: "walk", Fixtures.listJSON(places: [("a", 1, "0123456789abcdef")]))
        await tower.set(image: "walk/a.jpg", Data("something else".utf8))

        let outcome = try await SyncEngine(cache: cache).run(api: tower)

        #expect(outcome.missingPhotos == 1)
        #expect(cache.photoURL(listID: "walk", place: cache.loadLists()[0].places[0]) == nil)
    }

    @Test func seedIsInstalledOnceWithTheTowersVersion() throws {
        let cache = Fixtures.temporaryCache()
        defer { cache.removeEverything() }
        let seed = try #require(Bundle.main.url(forResource: "Seed", withExtension: nil))

        try cache.installSeed(from: seed)

        let data = try Data(contentsOf: seed.appendingPathComponent("nyc-christmas-lights/list.json"))
        #expect(cache.loadState().versions == ["nyc-christmas-lights": ListCache.version(of: data)])
        #expect(cache.loadState().photos["nyc-christmas-lights"]?.count == 13)
        let list = try #require(cache.loadLists().first)
        #expect(cache.photoURL(listID: list.id, place: list.places[0]) != nil)

        // A second install must not undo what a sync changed since.
        cache.remove(listID: "nyc-christmas-lights")
        try cache.installSeed(from: seed)
        #expect(cache.loadLists().isEmpty)
    }
}
