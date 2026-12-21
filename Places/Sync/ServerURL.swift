import Foundation

/// The tower address the app syncs from, and the rule for what the user may type.
enum ServerURL {
    static let defaultsKey = "serverURL"

    /// The phone reaches the tower over the tailnet (https). The simulator on the
    /// work Mac is not on the tailnet, so debug builds use the home network.
    static var standard: String {
        #if DEBUG
        "http://192.168.1.10:7522"
        #else
        "https://tower.taild152e4.ts.net:7523"
        #endif
    }

    struct Parsed: Equatable {
        var url: URL
        /// False for plain http, which is only accepted for an address on the local network.
        var isEncrypted: Bool
    }

    /// Accepts `https://host[:port]`, and `http://` only for a private IP address,
    /// `localhost` or a `.local` name. No path, query or credentials.
    static func parse(_ text: String) -> Parsed? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let components = URLComponents(string: trimmed),
              let scheme = components.scheme?.lowercased(),
              let host = components.host?.lowercased(), !host.isEmpty,
              components.user == nil, components.password == nil,
              components.query == nil, components.fragment == nil,
              components.path.isEmpty || components.path == "/" else { return nil }
        var clean = URLComponents()
        clean.scheme = scheme
        clean.host = host
        clean.port = components.port
        guard let url = clean.url else { return nil }
        switch scheme {
        case "https":
            return Parsed(url: url, isEncrypted: true)
        case "http" where isLocal(host):
            return Parsed(url: url, isEncrypted: false)
        default:
            return nil
        }
    }

    private static func isLocal(_ host: String) -> Bool {
        if host == "localhost" || host.hasSuffix(".local") { return true }
        let parts = host.split(separator: ".", omittingEmptySubsequences: false).map { part -> Int? in
            guard let value = Int(part), (0...255).contains(value), String(value) == part else { return nil }
            return value
        }
        guard parts.count == 4, let a = parts[0], let b = parts[1], parts[2] != nil, parts[3] != nil else { return false }
        // Only private and loopback addresses, plus the tailnet range: never a public one.
        switch (a, b) {
        case (10, _), (127, _), (192, 168), (169, 254): return true
        case (172, 16...31), (100, 64...127): return true
        default: return false
        }
    }
}
