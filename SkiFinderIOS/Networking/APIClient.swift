import Foundation

/// API base URL. Override per-build via Info.plist key `SkiFinderAPIBaseURL`
/// or at runtime by writing to `APIConfig.baseURL`.
enum APIConfig {
    static var baseURL: String = {
        if let s = Bundle.main.object(forInfoDictionaryKey: "SkiFinderAPIBaseURL") as? String, !s.isEmpty {
            return s
        }
        return "http://localhost:3333"
    }()
}

public struct APIError: Error, LocalizedError {
    public let status: Int
    public let detail: String?
    public var errorDescription: String? { detail ?? "HTTP \(status)" }
}

/// Lightweight HTTP client mirroring the web `base44Client` interface.
public actor APIClient {
    public static let shared = APIClient()
    private let session: URLSession

    private init() {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 30
        cfg.timeoutIntervalForResource = 60
        self.session = URLSession(configuration: cfg)
    }

    public func request<T: Decodable>(
        _ path: String,
        method: String = "GET",
        query: [String: String?] = [:],
        body: Data? = nil,
        contentType: String = "application/json",
        authenticated: Bool = true,
        retryOn401: Bool = true,
        as type: T.Type = T.self
    ) async throws -> T {
        let data = try await rawRequest(path, method: method, query: query, body: body,
                                        contentType: contentType, authenticated: authenticated, retryOn401: retryOn401)
        if data.isEmpty, let empty = EmptyResponse() as? T { return empty }
        let decoder = JSONDecoder()
        return try decoder.decode(T.self, from: data)
    }

    public func requestVoid(
        _ path: String,
        method: String = "GET",
        query: [String: String?] = [:],
        body: Data? = nil,
        contentType: String = "application/json",
        authenticated: Bool = true
    ) async throws {
        _ = try await rawRequest(path, method: method, query: query, body: body,
                                 contentType: contentType, authenticated: authenticated, retryOn401: true)
    }

    public func rawRequest(
        _ path: String,
        method: String,
        query: [String: String?],
        body: Data?,
        contentType: String,
        authenticated: Bool,
        retryOn401: Bool
    ) async throws -> Data {
        if authenticated { _ = try await AuthManager.shared.ensureToken() }

        var comps = URLComponents(string: APIConfig.baseURL + path)!
        let items = query.compactMap { (k, v) -> URLQueryItem? in
            guard let v = v else { return nil }
            return URLQueryItem(name: k, value: v)
        }
        if !items.isEmpty { comps.queryItems = items }

        var req = URLRequest(url: comps.url!)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            req.httpBody = body
            req.setValue(contentType, forHTTPHeaderField: "Content-Type")
        }
        if authenticated, let token = await AuthManager.shared.currentToken {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw APIError(status: 0, detail: "No HTTP response")
        }
        if http.statusCode == 401, retryOn401, authenticated {
            await AuthManager.shared.clearToken()
            _ = try await AuthManager.shared.ensureToken()
            return try await rawRequest(path, method: method, query: query, body: body,
                                        contentType: contentType, authenticated: true, retryOn401: false)
        }
        if http.statusCode == 204 { return Data() }
        if !(200..<300 ~= http.statusCode) {
            let detail = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            throw APIError(status: http.statusCode, detail: detail?["detail"] as? String)
        }
        return data
    }

    public struct EmptyResponse: Codable {}
}

extension Encodable {
    func encodedAsJSON() throws -> Data {
        let enc = JSONEncoder()
        return try enc.encode(self)
    }
}
