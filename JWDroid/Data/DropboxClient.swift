import AuthenticationServices
import CryptoKit
import Foundation
import Security
import UIKit

/// Dropbox over REST with OAuth 2.0 PKCE, using the same app key as the Android build.
final class DropboxClient: NSObject, ObservableObject {
    static let shared = DropboxClient()

    static let appKey = "56iwf25met95ck3"
    static let redirectURI = "db-56iwf25met95ck3://2/token"

    struct BackupEntry: Identifiable, Hashable {
        let name: String
        let size: Int
        let modified: Date?

        var id: String { name }
    }

    @Published private(set) var connected = false
    @Published private(set) var busy = false
    @Published var errorText: String?

    private let defaults = UserDefaults.standard
    private var authSession: ASWebAuthenticationSession?

    private override init() {
        super.init()
        connected = defaults.string(forKey: "dropbox_refresh") != nil || defaults.string(forKey: "dropbox_access") != nil
    }

    // MARK: - Authorization

    func connect() {
        errorText = nil
        let verifier = Self.randomVerifier()
        defaults.set(verifier, forKey: "dropbox_verifier")

        var components = URLComponents(string: "https://www.dropbox.com/oauth2/authorize")
        components?.queryItems = [
            URLQueryItem(name: "client_id", value: Self.appKey),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "code_challenge", value: Self.challenge(for: verifier)),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "token_access_type", value: "offline"),
            URLQueryItem(name: "redirect_uri", value: Self.redirectURI)
        ]
        guard let url = components?.url else { return }

        let session = ASWebAuthenticationSession(url: url, callbackURLScheme: "db-\(Self.appKey)") { [weak self] callback, error in
            guard let self else { return }
            if let error {
                self.errorText = error.localizedDescription
                return
            }
            guard let callback,
                  let code = URLComponents(url: callback, resolvingAgainstBaseURL: false)?
                    .queryItems?.first(where: { $0.name == "code" })?.value else {
                self.errorText = "Dropbox: no authorization code"
                return
            }
            Task { await self.exchange(code: code) }
        }
        session.presentationContextProvider = self
        session.prefersEphemeralWebBrowserSession = false
        authSession = session
        session.start()
    }

    func disconnect() {
        for key in ["dropbox_access", "dropbox_refresh", "dropbox_expiry", "dropbox_verifier"] {
            defaults.removeObject(forKey: key)
        }
        connected = false
    }

    private func exchange(code: String) async {
        let verifier = defaults.string(forKey: "dropbox_verifier") ?? ""
        var request = URLRequest(url: URL(string: "https://api.dropboxapi.com/oauth2/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let body = [
            "code": code,
            "grant_type": "authorization_code",
            "client_id": Self.appKey,
            "redirect_uri": Self.redirectURI,
            "code_verifier": verifier
        ]
        request.httpBody = body
            .map { "\($0.key)=\(Self.formEncode($0.value))" }
            .joined(separator: "&")
            .data(using: .utf8)

        do {
            let (data, _) = try await URLSession.shared.data(for: request)
            let tokens = try JSONDecoder().decode(TokenResponse.self, from: data)
            store(tokens)
            connected = true
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func refreshIfNeeded() async throws -> String {
        let expiry = defaults.double(forKey: "dropbox_expiry")
        if let access = defaults.string(forKey: "dropbox_access"), expiry > Date().timeIntervalSince1970 + 60 {
            return access
        }
        guard let refresh = defaults.string(forKey: "dropbox_refresh") else {
            throw DropboxError.notConnected
        }

        var request = URLRequest(url: URL(string: "https://api.dropboxapi.com/oauth2/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = [
            "grant_type": "refresh_token",
            "refresh_token": refresh,
            "client_id": Self.appKey
        ].map { "\($0.key)=\(Self.formEncode($0.value))" }.joined(separator: "&").data(using: .utf8)

        let (data, _) = try await URLSession.shared.data(for: request)
        let tokens = try JSONDecoder().decode(TokenResponse.self, from: data)
        store(tokens)
        return defaults.string(forKey: "dropbox_access") ?? ""
    }

    private func store(_ tokens: TokenResponse) {
        defaults.set(tokens.access_token, forKey: "dropbox_access")
        if let refresh = tokens.refresh_token {
            defaults.set(refresh, forKey: "dropbox_refresh")
        }
        let lifetime = Double(tokens.expires_in ?? 14_400)
        defaults.set(Date().timeIntervalSince1970 + lifetime, forKey: "dropbox_expiry")
    }

    // MARK: - Files

    func listBackups() async throws -> [BackupEntry] {
        busy = true
        defer { busy = false }

        let json = try await apiCall(
            url: "https://api.dropboxapi.com/2/files/list_folder",
            body: ["path": "", "recursive": false]
        )
        let decoded = try JSONDecoder().decode(ListResponse.self, from: json)
        return decoded.entries
            .filter { $0.tag == "file" && ($0.name.hasPrefix("backup_") || $0.name.hasPrefix("jwdroid_")) }
            .map { BackupEntry(name: $0.name, size: $0.size ?? 0, modified: Self.parseDate($0.server_modified)) }
            .sorted { $0.name > $1.name }
    }

    func upload(_ data: Data, name: String) async throws {
        busy = true
        defer { busy = false }

        let token = try await refreshIfNeeded()
        var request = URLRequest(url: URL(string: "https://content.dropboxapi.com/2/files/upload")!)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
        let argument = ["path": "/\(name)", "mode": "add", "autorename": true, "mute": true] as [String: Any]
        let argData = try JSONSerialization.data(withJSONObject: argument)
        request.setValue(String(data: argData, encoding: .utf8), forHTTPHeaderField: "Dropbox-API-Arg")
        request.httpBody = data

        let (_, response) = try await URLSession.shared.data(for: request)
        try Self.check(response)
    }

    func download(_ name: String) async throws -> Data {
        busy = true
        defer { busy = false }

        let token = try await refreshIfNeeded()
        var request = URLRequest(url: URL(string: "https://content.dropboxapi.com/2/files/download")!)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let argument = ["path": "/\(name)"]
        let argData = try JSONSerialization.data(withJSONObject: argument)
        request.setValue(String(data: argData, encoding: .utf8), forHTTPHeaderField: "Dropbox-API-Arg")

        let (data, response) = try await URLSession.shared.data(for: request)
        try Self.check(response)
        return data
    }

    func delete(_ name: String) async throws {
        busy = true
        defer { busy = false }
        _ = try await apiCall(
            url: "https://api.dropboxapi.com/2/files/delete_v2",
            body: ["path": "/\(name)"]
        )
    }

    // MARK: - Plumbing

    private func apiCall(url: String, body: [String: Any]) async throws -> Data {
        let token = try await refreshIfNeeded()
        var request = URLRequest(url: URL(string: url)!)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        try Self.check(response)
        return data
    }

    private static func check(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else { return }
        guard (200..<300).contains(http.statusCode) else {
            throw DropboxError.http(http.statusCode)
        }
    }

    private static func randomVerifier() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes).base64URLEncodedString()
    }

    private static func challenge(for verifier: String) -> String {
        let digest = SHA256.hash(data: Data(verifier.utf8))
        return Data(digest).base64URLEncodedString()
    }

    private static func formEncode(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? value
    }

    private static func parseDate(_ value: String?) -> Date? {
        guard let value else { return nil }
        let formatter = ISO8601DateFormatter()
        return formatter.date(from: value)
    }

    enum DropboxError: LocalizedError {
        case notConnected
        case http(Int)

        var errorDescription: String? {
            switch self {
            case .notConnected: return L.t("msg_drive_error")
            case .http(let code): return "Dropbox HTTP \(code)"
            }
        }
    }
}

extension DropboxClient: ASWebAuthenticationPresentationContextProviding {
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        MainActor.assumeIsolated {
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            for scene in scenes {
                if let window = scene.windows.first(where: { $0.isKeyWindow }) {
                    return window
                }
            }
            return ASPresentationAnchor()
        }
    }
}

private struct TokenResponse: Decodable {
    let access_token: String
    let refresh_token: String?
    let expires_in: Int?
}

private struct ListResponse: Decodable {
    struct Entry: Decodable {
        let tag: String
        let name: String
        let size: Int?
        let server_modified: String?

        enum CodingKeys: String, CodingKey {
            case tag = ".tag"
            case name
            case size
            case server_modified
        }
    }
    let entries: [Entry]
}

private extension Data {
    func base64URLEncodedString() -> String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
