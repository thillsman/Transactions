// Created by Tyler Hillsman on 12/02/26.
import Foundation
import TransactionsCore

actor DashboardAPI {
    private let session: URLSession
    init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 25
        configuration.timeoutIntervalForResource = 30
        configuration.httpShouldSetCookies = false
        configuration.httpCookieStorage = nil
        session = URLSession(configuration: configuration, delegate: RedirectBlocker(), delegateQueue: nil)
    }
    enum Route {
        case transactions(before: Int64?, sandbox: Bool)
        case customer(project: String, id: String)
        var path: String {
            switch self {
            case .transactions: "/v1/developers/me/transactions"
            case .customer(let project, let id): "/v1/developers/me/apps/\(Self.encode(project))/subscribers/\(Self.encode(id))"
            }
        }
        static func encode(_ value: String) -> String {
            value.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-._~")))!
        }
        var query: [URLQueryItem] {
            switch self {
            case .transactions(let before, let sandbox):
                var items = [URLQueryItem(name: "limit", value: "100"), URLQueryItem(name: "sandbox_mode", value: sandbox ? "true" : "false")]
                if let before { items.append(URLQueryItem(name: "start_from", value: String(before))) }
                return items
            case .customer: return []
            }
        }
    }
    func fetch(_ route: Route) async throws -> Data {
        guard let token = try SessionVault.read() else { throw ServiceError.authentication }
        return try await request(route, token: token, retry: true)
    }
    func verify(cookieHeader: String) async throws {
        let data = try await request(.transactions(before: nil, sandbox: false), token: cookieHeader, retry: false)
        _ = try JSONDecoder().decode(FeedPage.self, from: data)
    }
    private func request(_ route: Route, token: String, retry: Bool) async throws -> Data {
        var components = URLComponents(string: "https://app.revenuecat.com")!
        components.percentEncodedPath = route.path
        components.queryItems = route.query.isEmpty ? nil : route.query
        var request = URLRequest(url: components.url!)
        request.setValue(token.contains("=") ? token : "rc_auth_token=\(token)", forHTTPHeaderField: "Cookie")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Transactions/1.0.0 (macOS)", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse else { throw ServiceError.message("RevenueCat returned an invalid response.") }
        if response.statusCode == 401 || response.statusCode == 403 || (300..<400).contains(response.statusCode) {
            if retry, let refreshed = try? await refresh(token) {
                return try await self.request(route, token: refreshed, retry: false)
            }
            throw ServiceError.authentication
        }
        if response.statusCode == 429 {
            throw ServiceError.rateLimited(max(30, Int(response.value(forHTTPHeaderField: "Retry-After") ?? "60") ?? 60))
        }
        guard (200..<300).contains(response.statusCode) else {
            throw ServiceError.message("RevenueCat returned HTTP \(response.statusCode). Try refreshing in a moment.")
        }
        guard data.count < 16 * 1024 * 1024 else { throw ServiceError.message("RevenueCat returned an unexpectedly large response.") }
        return data
    }
    private func refresh(_ token: String) async throws -> String {
        let url = URL(string: "https://app.revenuecat.com/v1/developers/login/refresh-token")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(token.contains("=") ? token : "rc_auth_token=\(token)", forHTTPHeaderField: "Cookie")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data("{}".utf8)
        let (_, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse, (200..<300).contains(response.statusCode) else { throw ServiceError.authentication }
        let headers = response.allHeaderFields.reduce(into: [String: String]()) { result, item in
            if let key = item.key as? String, let value = item.value as? String { result[key] = value }
        }
        let cookies = HTTPCookie.cookies(withResponseHeaderFields: headers, for: url)
        let replacements = cookies.map { "\($0.name)=\($0.value)" }
        guard !replacements.isEmpty else { throw ServiceError.authentication }
        let replacedNames = Set(cookies.map(\.name))
        let previous = token.contains("=") ? token : "rc_auth_token=\(token)"
        let retained = previous.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }.filter {
            guard let name = $0.split(separator: "=", maxSplits: 1).first else { return false }
            return !replacedNames.contains(String(name))
        }
        let newToken = (retained + replacements).joined(separator: "; ")
        try SessionVault.save(newToken)
        return newToken
    }
}
