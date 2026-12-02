// Created by Tyler Hillsman on 12/02/26.
import Foundation
import TransactionsCore

enum CompanionCLI {
    static func run(_ arguments: [String]) async -> Int32 {
        do {
            let api = DashboardAPI()
            let command = arguments.first ?? "help"
            switch command {
            case "transactions":
                let before: Int64?
                if let index = arguments.firstIndex(of: "--before") {
                    guard arguments.indices.contains(index + 1), let value = Int64(arguments[index + 1]) else {
                        throw ServiceError.message("--before requires a millisecond timestamp.")
                    }
                    before = value
                } else { before = nil }
                let data = try await api.fetch(.transactions(before: before, sandbox: arguments.contains("--sandbox")))
                // Decode before emitting, so schema changes fail clearly instead of silently showing an empty feed.
                _ = try JSONDecoder().decode(FeedPage.self, from: data)
                FileHandle.standardOutput.write(data)
            case "customer-version":
                guard arguments.count == 3 else { throw ServiceError.message("Usage: customer-version PROJECT_ID APP_USER_ID") }
                let data = try await api.fetch(.customer(project: arguments[1], id: arguments[2]))
                struct Envelope: Decodable { let subscriber: CustomerVersion }
                let customer = try JSONDecoder().decode(Envelope.self, from: data).subscriber
                FileHandle.standardOutput.write(try JSONEncoder().encode(customer))
            case "auth-status":
                let authenticated = try SessionVault.read() != nil
                let pending = try SessionVault.read(account: "pending-session") != nil
                FileHandle.standardOutput.write(Data("{\"authenticated\":\(authenticated),\"pending\":\(pending)}\n".utf8))
            case "auth-check":
                guard var candidate = try SessionVault.read(account: "pending-session") ?? SessionVault.read() else {
                    throw ServiceError.authentication
                }
                if arguments.contains("--refresh") { candidate = try await api.refresh(candidate) }
                try await api.verify(sessionToken: candidate)
                try SessionVault.finishConnecting(candidate)
                print("{\"authenticated\":true}")
            case "help", "--help":
                print("""
                Transactions read-only RevenueCat companion CLI
                  Transactions --cli transactions [--before MILLISECONDS] [--sandbox]
                  Transactions --cli customer-version PROJECT_ID APP_USER_ID
                  Transactions --cli auth-status
                  Transactions --cli auth-check [--refresh]
                Connect the dashboard in the Mac app first. Session credentials remain in Keychain.
                """)
            default: throw ServiceError.message("Unknown companion command. Use --cli help.")
            }
            return 0
        } catch {
            let code: Int32
            var retryAfter: Int?
            switch error {
            case ServiceError.authentication: code = 4
            case ServiceError.rateLimited(let seconds): code = 6; retryAfter = seconds
            default: code = 1
            }
            var payload: [String: Any] = ["error": error.localizedDescription, "exit_code": code]
            if let retryAfter { payload["retry_after"] = retryAfter }
            if let data = try? JSONSerialization.data(withJSONObject: payload) { FileHandle.standardError.write(data) }
            return code
        }
    }
}
