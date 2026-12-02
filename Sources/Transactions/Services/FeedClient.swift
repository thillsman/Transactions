// Created by Tyler Hillsman on 12/02/26.
import Foundation
import TransactionsCore

struct FeedClient: TransactionFeed {
    func call(_ arguments: [String]) async throws -> Data {
        guard let executable = Bundle.main.executableURL else { throw ServiceError.message("Could not locate the companion CLI.") }
        let result = try await ProcessRunner().run(executable: executable, arguments: ["--cli"] + arguments)
        guard result.code == 0 else {
            if result.code == 4 { throw ServiceError.authentication }
            if result.code == 6 {
                let body = (try? JSONSerialization.jsonObject(with: result.error)) as? [String: Any]
                throw ServiceError.rateLimited(body?["retry_after"] as? Int ?? 60)
            }
            throw ServiceError.message("The transaction request failed. RevenueCat may be unavailable or its dashboard API may have changed.")
        }
        return result.data
    }
    func page(before: Int64?, sandbox: Bool) async throws -> FeedPage {
        var args = ["transactions"]
        if let before { args += ["--before", String(before)] }
        if sandbox { args.append("--sandbox") }
        return try JSONDecoder().decode(FeedPage.self, from: await call(args))
    }
    func version(project: String, customer: String) async throws -> CustomerVersion {
        try JSONDecoder().decode(CustomerVersion.self, from: await call(["customer-version", project, customer]))
    }
}
