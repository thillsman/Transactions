// Created by Tyler Hillsman on 12/02/26.
import Foundation
import Security

struct SessionVault {
    private static let service = "com.tylerhillsman.Transactions.dashboard"
    private static func query(account: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service, kSecAttrAccount as String: account]
    }
    static func read(account: String = "session") throws -> String? {
        var query = query(account: account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let result = SecItemCopyMatching(query as CFDictionary, &item)
        if result == errSecItemNotFound { return nil }
        guard result == errSecSuccess, let data = item as? Data,
              let token = String(data: data, encoding: .utf8) else {
            throw ServiceError.message("The dashboard session could not be read from Keychain (\(result)).")
        }
        return token
    }
    static func save(_ token: String, account: String = "session") throws {
        guard !token.isEmpty else { throw ServiceError.authentication }
        let attributes: [String: Any] = [kSecValueData as String: Data(token.utf8)]
        let query = query(account: account)
        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            var entry = query
            entry.merge(attributes) { _, new in new }
            entry[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            let result = SecItemAdd(entry as CFDictionary, nil)
            guard result == errSecSuccess else { throw ServiceError.message("Could not save the session in Keychain (\(result)).") }
        } else if status != errSecSuccess {
            throw ServiceError.message("Could not update the session in Keychain (\(status)).")
        }
    }
    static func delete(account: String = "session") throws {
        let status = SecItemDelete(query(account: account) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw ServiceError.message("Could not remove the dashboard session (\(status)).")
        }
    }
    static func finishConnecting(_ token: String) throws {
        try save(DashboardCredential(storedValue: token).token)
        try delete(account: "pending-session")
    }
}
