// Created by Tyler Hillsman on 12/02/26.
import Foundation

public enum TransactionStatus: String, Codable, CaseIterable, Identifiable, Sendable {
    case newSubscription = "New Sub", trial = "Trial", conversion = "Conversion", renewal = "Renewal"
    case oneTime = "One Time", family = "Family", refund = "Refund", cancelled = "Cancelled"
    public var id: String { rawValue }
    public var symbol: String {
        switch self {
        case .newSubscription: "plus.circle"
        case .trial: "clock"
        case .conversion: "checkmark.circle"
        case .renewal: "arrow.clockwise"
        case .oneTime: "bag"
        case .family: "person.2"
        case .refund: "arrow.uturn.backward"
        case .cancelled: "xmark.circle"
        }
    }
}
