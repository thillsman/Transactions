// Created by Tyler Hillsman on 12/02/26.
import Foundation

struct DashboardCredential: Sendable {
    static let cookieNames = ["__Host-Http-rc_auth_token", "__Host-rc_auth_token", "rc_auth_token"]
    let token: String

    init(storedValue: String) throws {
        let value = storedValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let cookies = value.split(separator: ";").compactMap { component -> (String, String)? in
            let pair = component.trimmingCharacters(in: .whitespaces).split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            guard pair.count == 2 else { return nil }
            return (String(pair[0]), String(pair[1]))
        }
        let selected = Self.cookieNames.lazy.compactMap { name in cookies.first { $0.0 == name }?.1 }.first ?? value
        let unquoted = selected.hasPrefix("\"") && selected.hasSuffix("\"") ? String(selected.dropFirst().dropLast()) : selected
        guard !unquoted.isEmpty, unquoted.range(of: "^[A-Za-z0-9._~-]+={0,2}$", options: .regularExpression) != nil else {
            throw ServiceError.authentication
        }
        token = unquoted
    }
}
