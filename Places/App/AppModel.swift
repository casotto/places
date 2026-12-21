import CoreLocation
import Network
import Observation
import SwiftUI

/// A place together with the list it belongs to.
struct PlaceRef: Hashable {
    var listID: String
    var placeID: String

    /// The id of the place's pin on the map.
    var pinID: String { "\(listID)/\(placeID)" }
}

/// One row of the panel, and one pin on the map.
struct PlaceEntry: Identifiable, Equatable {
    var list: PlaceList
    var place: Place
    /// Metres from the phone, when its position is known.
    var distance: Double?

    var ref: PlaceRef { PlaceRef(listID: list.id, placeID: place.id) }
    var id: String { ref.pinID }
    /// The stop number of a route; nil for an area's pins.
    var badge: String? { list.kind == .route ? place.order.map(String.init) : nil }
    var colorHex: String { list.colorHex(for: place) }
}

enum PanelRoute: Hashable {
    case place(PlaceRef)
    case settings
}

/// Something the map should move to once. The id makes each request distinct.
struct CameraRequest: Equatable {
    enum Target: Equatable {
        case fitPins
        case place(PlaceRef)
        case user
    }

    var target: Target
    var id = UUID()
}

@MainActor
@Observable
final class AppModel {
    enum SyncStatus: Equatable {
        case notSynced
        case syncing
        case synced(Date)
        case offline
        case failed(String)
    }

    enum SortMode: String, CaseIterable, Identifiable {
        case listOrder
        case nearest
        var id: String { rawValue }
    }

    // MARK: State the views read

    private(set) var lists: [PlaceList] = []
    private(set) var hiddenListIDs: Set<String> = []
    private(set) var syncStatus: SyncStatus = .notSynced
    /// The last failure, kept after a later success so it can still be read in Settings.
    private(set) var lastError: String?
    private(set) var serverURLText: String
    var sortMode: SortMode = .listOrder
    var path: [PanelRoute] = []
    var detent: PresentationDetent = .medium
    var cameraRequest: CameraRequest?

    let location: LocationProvider
    let cache: ListCache

    // MARK: Private

    @ObservationIgnored private let config: LaunchConfig
    @ObservationIgnored private let engine: SyncEngine
    @ObservationIgnored private let defaults: UserDefaults?
    @ObservationIgnored private var syncTask: Task<Void, Never>?
    @ObservationIgnored private var retryTask: Task<Void, Never>?
    @ObservationIgnored private var syncAgain = false
    @ObservationIgnored private var failures = 0
    @ObservationIgnored private var isActive = false
    @ObservationIgnored private let pathMonitor = NWPathMonitor()

    private static let hiddenKey = "hiddenListIDs"

    init(config: LaunchConfig) {
        self.config = config
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        if config.uiTestReset {
            // A throwaway cache and no saved settings: a test never sees another test's state.
            cache = ListCache(root: FileManager.default.temporaryDirectory.appendingPathComponent("ui-test-lists"))
            cache.removeEverything()
            defaults = nil
        } else {
            cache = ListCache(root: support.appendingPathComponent("Lists", isDirectory: true))
            defaults = .standard
        }
        engine = SyncEngine(cache: cache)
        location = LocationProvider(fixed: config.userLocation, enabled: !config.uiTestReset)
        serverURLText = config.syncBaseURL ?? defaults?.string(forKey: ServerURL.defaultsKey) ?? ServerURL.standard
        hiddenListIDs = Set(defaults?.stringArray(forKey: Self.hiddenKey) ?? [])

        if !config.noSeed, let seed = Bundle.main.url(forResource: "Seed", withExtension: nil) {
            try? cache.installSeed(from: seed)
        }
        lists = cache.loadLists()
        if let last = cache.loadState().lastSyncedAt {
            syncStatus = .synced(last)
        }

        pathMonitor.pathUpdateHandler = { [weak self] path in
            guard path.status == .satisfied else { return }
            Task { @MainActor in self?.networkCameBack() }
        }
        pathMonitor.start(queue: DispatchQueue(label: "places.path-monitor"))
    }

    // MARK: Lists and places

    var visibleLists: [PlaceList] {
        lists.filter { !hiddenListIDs.contains($0.id) }
    }

    /// The places of the visible lists: in list order, or nearest first.
    var entries: [PlaceEntry] {
        let here = location.coordinate
        let all = visibleLists.flatMap { list in
            list.orderedPlaces.map { place in
                PlaceEntry(list: list, place: place,
                           distance: here.map { Geo.distance(from: $0, to: place.coordinate) })
            }
        }
        guard sortMode == .nearest, here != nil else { return all }
        return all.sorted { ($0.distance ?? .infinity) < ($1.distance ?? .infinity) }
    }

    func entry(_ ref: PlaceRef) -> PlaceEntry? {
        guard let list = lists.first(where: { $0.id == ref.listID }),
              let place = list.places.first(where: { $0.id == ref.placeID }) else { return nil }
        return PlaceEntry(list: list, place: place,
                          distance: location.coordinate.map { Geo.distance(from: $0, to: place.coordinate) })
    }

    var selection: PlaceRef? {
        for route in path.reversed() {
            if case .place(let ref) = route { return ref }
        }
        return nil
    }

    func isVisible(_ list: PlaceList) -> Bool {
        !hiddenListIDs.contains(list.id)
    }

    func toggle(_ list: PlaceList) {
        if hiddenListIDs.contains(list.id) {
            hiddenListIDs.remove(list.id)
        } else {
            hiddenListIDs.insert(list.id)
            if selection?.listID == list.id { path = [] }
        }
        defaults?.set(hiddenListIDs.sorted(), forKey: Self.hiddenKey)
        cameraRequest = CameraRequest(target: .fitPins)
    }

    /// Opens a place: from its row, its pin, or the next/previous buttons.
    func select(_ ref: PlaceRef) {
        guard entry(ref) != nil else { return }
        path = [.place(ref)]
        if detent == .large || detent == Self.peekDetent { detent = .medium }
        cameraRequest = CameraRequest(target: .place(ref))
    }

    /// The stop before or after a place in its list's order.
    func neighbour(of ref: PlaceRef, offset: Int) -> PlaceEntry? {
        guard let list = lists.first(where: { $0.id == ref.listID }), list.kind == .route else { return nil }
        let ordered = list.orderedPlaces
        guard let index = ordered.firstIndex(where: { $0.id == ref.placeID }),
              ordered.indices.contains(index + offset) else { return nil }
        return entry(PlaceRef(listID: list.id, placeID: ordered[index + offset].id))
    }

    func showAllPins() {
        cameraRequest = CameraRequest(target: .fitPins)
    }

    func showUser() {
        location.request()
        if location.coordinate != nil {
            cameraRequest = CameraRequest(target: .user)
        }
    }

    func setSort(_ mode: SortMode) {
        if mode == .nearest { location.request() }
        sortMode = mode
    }

    static let peekDetent = PresentationDetent.height(132)

    // MARK: Sync

    /// What the status line shows; also what UI tests read (`sync.status`).
    var syncStatusText: String {
        switch syncStatus {
        case .notSynced: "Not synced yet"
        case .syncing: "Syncing…"
        case .synced(let date): "Synced \(date.formatted(date: .omitted, time: .shortened))"
        case .offline: "Offline"
        case .failed(let reason): "Error: \(reason)"
        }
    }

    var serverURL: ServerURL.Parsed? {
        ServerURL.parse(serverURLText)
    }

    /// Saves a new tower address and syncs from it. False when the text is not acceptable.
    func setServerURL(_ text: String) -> Bool {
        guard let parsed = ServerURL.parse(text) else { return false }
        serverURLText = parsed.url.absoluteString
        defaults?.set(serverURLText, forKey: ServerURL.defaultsKey)
        sync()
        return true
    }

    func scenePhaseChanged(to phase: ScenePhase) {
        switch phase {
        case .active:
            isActive = true
            // Live GPS is the point of the app, so it asks on the first launch.
            location.request()
            sync()
        case .background:
            isActive = false
            retryTask?.cancel()
            retryTask = nil
            location.pause()
        default:
            break
        }
    }

    /// Starts a pass, or queues one more if a pass is running. Never two at once.
    func sync() {
        retryTask?.cancel()
        retryTask = nil
        guard syncTask == nil else {
            syncAgain = true
            return
        }
        let api: ListsAPI
        if config.forceOffline {
            api = OfflineListsAPI()
        } else if let parsed = serverURL {
            api = HTTPListsAPI(baseURL: parsed.url)
        } else {
            syncStatus = .failed("server address not valid")
            lastError = "server address not valid"
            return
        }
        syncStatus = .syncing
        syncTask = Task { [engine] in
            let result: Result<SyncEngine.Outcome, Error>
            do {
                result = .success(try await engine.run(api: api))
            } catch {
                result = .failure(error)
            }
            self.finishSync(result)
        }
    }

    private func finishSync(_ result: Result<SyncEngine.Outcome, Error>) {
        syncTask = nil
        switch result {
        case .success(let outcome):
            failures = 0
            lists = cache.loadLists()
            if let ref = selection, entry(ref) == nil { path = [] }
            syncStatus = .synced(cache.loadState().lastSyncedAt ?? .now)
            if !outcome.skipped.isEmpty {
                lastError = "could not read: \(outcome.skipped.joined(separator: ", "))"
            }
        case .failure(let error):
            failures += 1
            if error is CancellationError {
                syncStatus = .notSynced
            } else if let syncError = error as? SyncError {
                syncStatus = syncError.isOffline ? .offline : .failed(syncError.shortText)
                lastError = "\(Date.now.formatted(date: .abbreviated, time: .shortened)): \(syncError.shortText)"
            } else {
                syncStatus = .failed("could not save")
                lastError = "\(Date.now.formatted(date: .abbreviated, time: .shortened)): \(error.localizedDescription)"
            }
            scheduleRetry()
        }
        if syncAgain {
            syncAgain = false
            sync()
        }
    }

    /// Retries with a growing pause (2 s, 4 s … 60 s) while the app is in front.
    private func scheduleRetry() {
        guard isActive, retryTask == nil else { return }
        let delay = min(60, pow(2, Double(min(failures, 6))))
        retryTask = Task {
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            self.retryTask = nil
            self.sync()
        }
    }

    private func networkCameBack() {
        guard isActive else { return }
        switch syncStatus {
        case .offline, .failed, .notSynced: sync()
        default: break
        }
    }
}
