// Created by Tyler Hillsman on 12/02/26.
import Foundation
import TransactionsCore

protocol TransactionFeed: Sendable {
    func page(before: Int64?, sandbox: Bool) async throws -> FeedPage
    func version(project: String, customer: String) async throws -> CustomerVersion
}
