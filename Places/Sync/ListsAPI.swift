import Foundation

/// Why a sync pass stopped. The short text is what the status line shows.
enum SyncError: Error, Equatable {
    /// `-syncForceOffline YES`: fail on purpose, without touching the network.
    case forcedOffline
    case unreachable
    case http(Int)
    case badResponse(String)

    var shortText: String {
        switch self {
        case .forcedOffline, .unreachable: "unreachable"
        case .http(let code): "HTTP \(code)"
        case .badResponse(let what): what
        }
    }

    /// True when the tower could not be reached at all, as opposed to answering badly.
    var isOffline: Bool {
        self == .forcedOffline || self == .unreachable
    }
}

/// The three reads the tower offers. A protocol so tests can stand in for the tower.
protocol ListsAPI: Sendable {
    func index() async throws -> [ListSummary]
    func list(id: String) async throws -> Data
    func image(listID: String, file: String) async throws -> Data
}

struct HTTPListsAPI: ListsAPI {
    static let maxIndexBytes = 1 << 20
    static let maxListBytes = 4 << 20
    static let maxImageBytes = 2 << 20

    let baseURL: URL
    private let session: URLSession

    init(baseURL: URL) {
        self.baseURL = baseURL
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 60
        configuration.waitsForConnectivity = false
        // The app keeps its own copy and compares versions, so no HTTP cache in between.
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: configuration)
    }

    func index() async throws -> [ListSummary] {
        let data = try await get(["lists"], limit: Self.maxIndexBytes)
        guard let items = try? JSONDecoder().decode([ListSummary].self, from: data) else {
            throw SyncError.badResponse("index not readable")
        }
        return items
    }

    func list(id: String) async throws -> Data {
        try await get(["lists", "\(id).json"], limit: Self.maxListBytes)
    }

    func image(listID: String, file: String) async throws -> Data {
        try await get(["lists", listID, "img", file], limit: Self.maxImageBytes)
    }

    private func get(_ path: [String], limit: Int) async throws -> Data {
        let url = path.reduce(baseURL) { $0.appendingPathComponent($1) }
        do {
            return try await read(url, limit: limit)
        } catch let error as SyncError {
            throw error
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch {
            throw SyncError.unreachable
        }
    }

    /// Reads the body as it arrives and stops at the limit, so an oversized answer
    /// is never held in memory whole.
    private func read(_ url: URL, limit: Int) async throws -> Data {
        let (bytes, response) = try await session.bytes(from: url)
        guard let http = response as? HTTPURLResponse else { throw SyncError.badResponse("not HTTP") }
        guard http.statusCode == 200 else { throw SyncError.http(http.statusCode) }
        guard http.expectedContentLength <= Int64(limit) else { throw SyncError.badResponse("response too large") }
        var data = Data()
        data.reserveCapacity(max(0, min(limit, Int(http.expectedContentLength))))
        for try await byte in bytes {
            guard data.count < limit else {
                bytes.task.cancel()
                throw SyncError.badResponse("response too large")
            }
            data.append(byte)
        }
        return data
    }
}

/// Stands in for the tower when `-syncForceOffline YES` is set.
struct OfflineListsAPI: ListsAPI {
    func index() async throws -> [ListSummary] { throw SyncError.forcedOffline }
    func list(id: String) async throws -> Data { throw SyncError.forcedOffline }
    func image(listID: String, file: String) async throws -> Data { throw SyncError.forcedOffline }
}
