// Created by Tyler Hillsman on 12/02/26.
import Foundation

public enum PricePreset: String, Codable, CaseIterable, Identifiable, Sendable {
    case all = "Any price", free = "Free", underTen = "Under $10", tenToFifty = "$10–$50", fiftyToHundred = "$50–$100", hundredPlus = "$100+", custom = "Custom Range…"
    public var id: String { rawValue }
    public func matches(_ price: Decimal, minimum: Decimal?, maximum: Decimal?) -> Bool {
        switch self {
        case .all: true
        case .free: price == 0
        case .underTen: price > 0 && price < 10
        case .tenToFifty: price >= 10 && price < 50
        case .fiftyToHundred: price >= 50 && price < 100
        case .hundredPlus: price >= 100
        case .custom: (minimum == nil || price >= minimum!) && (maximum == nil || price <= maximum!)
        }
    }
}
