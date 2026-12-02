// Created by Tyler Hillsman on 12/02/26.
import Foundation

public struct FeedPage: Codable, Sendable {
    public let transactions: [RevenueTransaction]
    public let firstPurchaseMS: Int64?
    public let lastPurchaseMS: Int64?
    enum CodingKeys: String, CodingKey {
        case transactions, firstPurchaseMS = "first_purchase_ms", lastPurchaseMS = "last_purchase_ms"
    }
}
