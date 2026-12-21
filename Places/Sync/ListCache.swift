import CryptoKit
import Foundation

/// The lists saved on the phone, so the map works with the tower out of reach.
///
///     <root>/state.json                       what is saved, and which version
///     <root>/lists/<id>/list.json
///     <root>/lists/<id>/img/<file>
///
/// `SyncEngine` is the only writer. Views read photos straight from the files.
struct ListCache: Sendable {
    struct State: Codable, Equatable {
        /// List id → the version (hash of list.json) that is saved.
        var versions: [String: String] = [:]
        /// List id → photo file → the hash of the saved file.
        var photos: [String: [String: String]] = [:]
        var lastSyncedAt: Date?
    }

    let root: URL

    private var stateURL: URL { root.appendingPathComponent("state.json") }
    private var listsURL: URL { root.appendingPathComponent("lists", isDirectory: true) }

    private func folder(_ id: String) -> URL { listsURL.appendingPathComponent(id, isDirectory: true) }
    private func listURL(_ id: String) -> URL { folder(id).appendingPathComponent("list.json") }
    private func imageFolder(_ id: String) -> URL { folder(id).appendingPathComponent("img", isDirectory: true) }

    /// The same value the tower puts in the index: the start of the file's sha256.
    static func version(of data: Data) -> String {
        String(SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined().prefix(16))
    }

    var hasState: Bool {
        FileManager.default.fileExists(atPath: stateURL.path)
    }

    func loadState() -> State {
        guard let data = try? Data(contentsOf: stateURL),
              let state = try? Self.decoder.decode(State.self, from: data) else { return State() }
        return state
    }

    func save(_ state: State) throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try Self.encoder.encode(state).write(to: stateURL, options: .atomic)
    }

    /// Every saved list that still decodes, by title.
    func loadLists() -> [PlaceList] {
        loadState().versions.keys.compactMap { id in
            guard let data = try? Data(contentsOf: listURL(id)) else { return nil }
            return try? PlaceList.decode(data, expectedID: id)
        }
        .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    func store(listData: Data, id: String) throws {
        try FileManager.default.createDirectory(at: imageFolder(id), withIntermediateDirectories: true)
        try listData.write(to: listURL(id), options: .atomic)
    }

    func store(photo data: Data, listID: String, file: String) throws {
        try FileManager.default.createDirectory(at: imageFolder(listID), withIntermediateDirectories: true)
        try data.write(to: imageFolder(listID).appendingPathComponent(file), options: .atomic)
    }

    /// Deletes photo files the list no longer names.
    func prunePhotos(listID: String, keeping files: Set<String>) {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: imageFolder(listID).path)) ?? []
        for name in names where !files.contains(name) {
            try? FileManager.default.removeItem(at: imageFolder(listID).appendingPathComponent(name))
        }
    }

    func remove(listID: String) {
        try? FileManager.default.removeItem(at: folder(listID))
    }

    func removeEverything() {
        try? FileManager.default.removeItem(at: root)
    }

    /// The saved photo of a place, or nil while it has not been downloaded.
    func photoURL(listID: String, place: Place) -> URL? {
        guard let photo = place.photo, Slug.isValid(listID), Slug.isImageName(photo.file) else { return nil }
        let url = imageFolder(listID).appendingPathComponent(photo.file)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    /// Copies the lists shipped inside the app into an empty cache, so the first
    /// launch shows something before (or without) the tower. The seed gets the
    /// version the tower would report, so an unchanged list is not downloaded again.
    func installSeed(from seed: URL) throws {
        guard !hasState else { return }
        var state = State()
        let ids = (try? FileManager.default.contentsOfDirectory(atPath: seed.path)) ?? []
        for id in ids.sorted() where Slug.isValid(id) {
            let source = seed.appendingPathComponent(id, isDirectory: true)
            guard let data = try? Data(contentsOf: source.appendingPathComponent("list.json")),
                  let list = try? PlaceList.decode(data, expectedID: id) else { continue }
            try store(listData: data, id: id)
            var photos: [String: String] = [:]
            for photo in list.places.compactMap(\.photo) {
                let file = source.appendingPathComponent("img").appendingPathComponent(photo.file)
                guard let bytes = try? Data(contentsOf: file) else { continue }
                try store(photo: bytes, listID: id, file: photo.file)
                photos[photo.file] = Self.version(of: bytes)
            }
            state.versions[id] = Self.version(of: data)
            state.photos[id] = photos
        }
        try save(state)
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}
