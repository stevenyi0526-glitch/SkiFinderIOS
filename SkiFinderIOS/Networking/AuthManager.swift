import Foundation
import SwiftUI

/// Mirrors the web's anonymous-bootstrap flow: on first launch, POST
/// `/api/auth/register-anonymous`, store creds in Keychain-equivalent
/// (UserDefaults here for simplicity), and use the JWT for subsequent calls.
@MainActor
public final class AuthManager: ObservableObject {
    public static let shared = AuthManager()

    @Published public private(set) var user: UserAccount?
    @Published public private(set) var isLoading: Bool = false
    /// Bumped on each explicit sign-in/registration. Views observe this to pop
    /// navigation back to the root — after logging in via a pushed Login (or a
    /// Login→Register→Login chain), the user should land on the tab's home, not
    /// on whatever auth screen sat beneath. Deliberately NOT bumped on logout or
    /// account deletion (those flows manage their own UI).
    @Published public private(set) var authEpoch: Int = 0

    private let kToken = "skifinder_token"
    private let kEmail = "skifinder_email"
    private let kPassword = "skifinder_password"

    public private(set) var currentToken: String?
    private var bootstrapTask: Task<String, Error>?

    private init() {
        self.currentToken = UserDefaults.standard.string(forKey: kToken)
    }

    public func bootstrap() async {
        do {
            _ = try await ensureToken()
            await refreshUser()
        } catch {
            print("Auth bootstrap failed: \(error)")
        }
    }

    public func ensureToken() async throws -> String {
        if let t = currentToken { return t }
        if let existing = bootstrapTask { return try await existing.value }
        let task = Task<String, Error> { [weak self] in
            guard let self else { throw APIError(status: 0, detail: "deinit") }
            if let stored = try? await self.loginStored() { return stored }
            return try await self.registerAnonymous()
        }
        bootstrapTask = task
        defer { bootstrapTask = nil }
        return try await task.value
    }

    public func clearToken() {
        currentToken = nil
        UserDefaults.standard.removeObject(forKey: kToken)
    }

    public func logout() {
        clearToken()
        UserDefaults.standard.removeObject(forKey: kEmail)
        UserDefaults.standard.removeObject(forKey: kPassword)
        user = nil
        Task { await bootstrap() }
    }

    public func login(email: String, password: String) async throws {
        var comps = URLComponents(string: APIConfig.baseURL + "/api/auth/login")!
        var req = URLRequest(url: comps.url!)
        req.httpMethod = "POST"
        let bodyStr = "username=\(percentEncode(email))&password=\(percentEncode(password))"
        req.httpBody = bodyStr.data(using: .utf8)
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, 200..<300 ~= http.statusCode else {
            let err = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            throw APIError(status: (resp as? HTTPURLResponse)?.statusCode ?? 0, detail: err?["detail"] as? String)
        }
        let token = try JSONDecoder().decode(AuthTokenResponse.self, from: data)
        currentToken = token.access_token
        UserDefaults.standard.set(token.access_token, forKey: kToken)
        UserDefaults.standard.set(email, forKey: kEmail)
        UserDefaults.standard.set(password, forKey: kPassword)
        _ = comps
        await refreshUser()
        authEpoch += 1
    }

    public func register(email: String, password: String, name: String) async throws {
        struct Payload: Codable { let email: String; let password: String; let name: String }
        let body = try Payload(email: email, password: password, name: name).encodedAsJSON()
        var req = URLRequest(url: URL(string: APIConfig.baseURL + "/api/auth/register")!)
        req.httpMethod = "POST"
        req.httpBody = body
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, 200..<300 ~= http.statusCode else {
            let err = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            throw APIError(status: (resp as? HTTPURLResponse)?.statusCode ?? 0, detail: err?["detail"] as? String)
        }
        let token = try JSONDecoder().decode(AuthTokenResponse.self, from: data)
        currentToken = token.access_token
        UserDefaults.standard.set(token.access_token, forKey: kToken)
        UserDefaults.standard.set(email, forKey: kEmail)
        UserDefaults.standard.set(password, forKey: kPassword)
        await refreshUser()
        authEpoch += 1
    }

    /// Permanently delete the current account, then wipe all local session
    /// state. On success the deleted account's token/credentials/profile are
    /// removed and a fresh anonymous session is bootstrapped, returning the
    /// user to the signed-out (guest) state.
    public func deleteAccount() async throws {
        try await API.Account.delete()
        logout()
    }

    public func refreshUser() async {
        do {
            let me: UserAccount = try await APIClient.shared.request("/api/auth/me")
            self.user = me
        } catch {
            self.user = nil
        }
    }

    public func updateMe(name: String? = nil, language: String? = nil) async throws {
        struct Payload: Codable { var name: String?; var language: String? }
        let body = try Payload(name: name, language: language).encodedAsJSON()
        let me: UserAccount = try await APIClient.shared.request("/api/auth/me", method: "PATCH", body: body)
        self.user = me
    }

    // MARK: - Internals

    private func loginStored() async throws -> String {
        guard let email = UserDefaults.standard.string(forKey: kEmail),
              let pwd = UserDefaults.standard.string(forKey: kPassword) else {
            throw APIError(status: 0, detail: "No stored creds")
        }
        var req = URLRequest(url: URL(string: APIConfig.baseURL + "/api/auth/login")!)
        req.httpMethod = "POST"
        let bodyStr = "username=\(percentEncode(email))&password=\(percentEncode(pwd))"
        req.httpBody = bodyStr.data(using: .utf8)
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, 200..<300 ~= http.statusCode else {
            throw APIError(status: (resp as? HTTPURLResponse)?.statusCode ?? 0, detail: "Stored login failed")
        }
        let token = try JSONDecoder().decode(AuthTokenResponse.self, from: data)
        currentToken = token.access_token
        UserDefaults.standard.set(token.access_token, forKey: kToken)
        return token.access_token
    }

    private func registerAnonymous() async throws -> String {
        var req = URLRequest(url: URL(string: APIConfig.baseURL + "/api/auth/register-anonymous")!)
        req.httpMethod = "POST"
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, 200..<300 ~= http.statusCode else {
            throw APIError(status: (resp as? HTTPURLResponse)?.statusCode ?? 0, detail: "Anonymous register failed")
        }
        let token = try JSONDecoder().decode(AnonymousTokenResponse.self, from: data)
        currentToken = token.access_token
        UserDefaults.standard.set(token.access_token, forKey: kToken)
        UserDefaults.standard.set(token.email, forKey: kEmail)
        UserDefaults.standard.set(token.password, forKey: kPassword)
        return token.access_token
    }

    private func percentEncode(_ s: String) -> String {
        s.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? s
    }
}
