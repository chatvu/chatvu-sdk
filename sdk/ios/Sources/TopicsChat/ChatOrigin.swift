import CryptoKit
import Foundation
import Security

struct ChatOrigin {
    let embedURL: URL
    let origin: String

    init?(baseURL: URL) {
        guard var parts = URLComponents(url: baseURL, resolvingAgainstBaseURL: false),
              let scheme = parts.scheme?.lowercased(),
              let host = parts.host?.lowercased(), !host.isEmpty,
              parts.user == nil, parts.password == nil, parts.fragment == nil, parts.query == nil,
              parts.path.isEmpty || parts.path == "/" else { return nil }

        let isLoopback = ["127.0.0.1", "localhost", "[::1]", "::1"].contains(host)
        guard scheme == "https" || (scheme == "http" && isLoopback) else { return nil }
        parts.scheme = scheme
        parts.host = host
        if parts.port == (scheme == "https" ? 443 : 80) { parts.port = nil }
        parts.path = ""
        guard let origin = parts.string else { return nil }
        parts.path = "/embed/"
        parts.queryItems = [URLQueryItem(name: "sdk", value: "1")]
        guard let embedURL = parts.url else { return nil }

        self.origin = origin
        self.embedURL = embedURL
    }

    func allows(_ url: URL?) -> Bool {
        guard let url, var parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let scheme = parts.scheme?.lowercased(),
              parts.path == "/embed/", parts.queryItems == [URLQueryItem(name: "sdk", value: "1")],
              parts.user == nil, parts.password == nil, parts.fragment == nil else { return false }
        parts.scheme = scheme
        parts.host = parts.host?.lowercased()
        if parts.port == (scheme == "https" ? 443 : 80) { parts.port = nil }
        return parts.url == embedURL
    }
}

enum InstallationKey {
    enum Failure: LocalizedError {
        case unavailable
        var errorDescription: String? { "This device could not store its chat installation key." }
    }

    static func get(origin: String, appKey: String) throws -> String {
        let address = SHA256.hash(data: Data((origin + "\n" + appKey).utf8))
            .map { String(format: "%02x", $0) }.joined()
        let lookup: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "ai.topics.chat.installation.v1",
            kSecAttrAccount as String: address,
        ]
        if let prior = try read(lookup) { return prior }

        var bytes = Data(count: 32)
        let randomStatus = bytes.withUnsafeMutableBytes { region in
            SecRandomCopyBytes(kSecRandomDefault, region.count, region.baseAddress!)
        }
        guard randomStatus == errSecSuccess else { throw Failure.unavailable }
        let key = bytes.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        var item = lookup
        item[kSecValueData as String] = Data(key.utf8)
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let status = SecItemAdd(item as CFDictionary, nil)
        if status == errSecDuplicateItem, let existing = try read(lookup) { return existing }
        guard status == errSecSuccess else { throw Failure.unavailable }
        return key
    }

    private static func read(_ lookup: [String: Any]) throws -> String? {
        var query = lookup
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let bytes = result as? Data,
              let value = String(data: bytes, encoding: .utf8), value.count == 43 else {
            throw Failure.unavailable
        }
        return value
    }
}
