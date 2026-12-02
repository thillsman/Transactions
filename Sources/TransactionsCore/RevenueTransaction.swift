// Created by Tyler Hillsman on 12/02/26.
import Foundation

public struct RevenueTransaction: Codable, Identifiable, Sendable, Equatable {
    public let app: Project
    public let subscriberID: String
    public let storeTransactionID: String
    public let productIdentifier: String
    public let productDisplayName: String?
    public let purchaseDate: String
    public let expiresDate: String?
    public let revenue: Decimal?
    public let store: String
    public let subscriberCountryCode: String?
    public let isSandbox: Bool
    public let isTrialPeriod: Bool
    public let isTrialConversion: Bool
    public let isRenewal: Bool
    public let ownershipType: String?
    public let wasRefunded: Bool
    public let unsubscribeDetectedAt: String?

    public var id: String { [app.dashboardID, store, storeTransactionID, subscriberID, purchaseDate].joined(separator: "|") }
    public var customerKey: String { app.dashboardID + "|" + subscriberID }
    public var title: String { productDisplayName.flatMap { $0.isEmpty ? nil : $0 } ?? productIdentifier }
    public let purchasedAt: Date
    public var isFamily: Bool { ownershipType?.uppercased() == "FAMILY_SHARED" }
    public var isCancelled: Bool { unsubscribeDetectedAt != nil }
    public var price: Decimal { revenue ?? 0 }
    public var status: TransactionStatus {
        if wasRefunded { return .refund }
        if isFamily { return .family }
        if isCancelled { return .cancelled }
        if isTrialConversion { return .conversion }
        if isTrialPeriod { return .trial }
        if isRenewal { return .renewal }
        return expiresDate == nil ? .oneTime : .newSubscription
    }
    public var customerURL: URL {
        var u = URLComponents(string: "https://app.revenuecat.com")!
        let safe = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))
        let project = app.dashboardID.addingPercentEncoding(withAllowedCharacters: safe)!
        let customer = subscriberID.addingPercentEncoding(withAllowedCharacters: safe)!
        u.percentEncodedPath = "/projects/\(project)/customers/\(customer)"
        return u.url!
    }
    public func matchesStatus(_ value: TransactionStatus) -> Bool {
        switch value {
        case .refund: wasRefunded
        case .cancelled: isCancelled
        case .family: isFamily
        case .trial: isTrialPeriod
        case .conversion: isTrialConversion
        case .renewal: isRenewal && !isTrialConversion
        case .oneTime: expiresDate == nil && !isTrialPeriod && !isFamily
        case .newSubscription: expiresDate != nil && !isTrialPeriod && !isTrialConversion && !isRenewal && !isFamily
        }
    }
    public static func parseDate(_ value: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        if let d = formatter.date(from: value) { return d }
        formatter.formatOptions.insert(.withFractionalSeconds)
        return formatter.date(from: value)
    }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        app = try c.decode(Project.self, forKey: .app)
        subscriberID = try c.decode(String.self, forKey: .subscriberID)
        storeTransactionID = try c.decode(String.self, forKey: .storeTransactionID)
        productIdentifier = try c.decode(String.self, forKey: .productIdentifier)
        productDisplayName = try c.decodeIfPresent(String.self, forKey: .productDisplayName)
        purchaseDate = try c.decode(String.self, forKey: .purchaseDate)
        guard let date = Self.parseDate(purchaseDate) else {
            throw DecodingError.dataCorruptedError(forKey: .purchaseDate, in: c, debugDescription: "Invalid transaction timestamp")
        }
        purchasedAt = date
        expiresDate = try c.decodeIfPresent(String.self, forKey: .expiresDate)
        revenue = try c.decodeIfPresent(Decimal.self, forKey: .revenue)
        store = try c.decode(String.self, forKey: .store)
        subscriberCountryCode = try c.decodeIfPresent(String.self, forKey: .subscriberCountryCode)
        isSandbox = try c.decode(Bool.self, forKey: .isSandbox)
        isTrialPeriod = try c.decode(Bool.self, forKey: .isTrialPeriod)
        isTrialConversion = try c.decode(Bool.self, forKey: .isTrialConversion)
        isRenewal = try c.decode(Bool.self, forKey: .isRenewal)
        ownershipType = try c.decodeIfPresent(String.self, forKey: .ownershipType)
        wasRefunded = try c.decode(Bool.self, forKey: .wasRefunded)
        unsubscribeDetectedAt = try c.decodeIfPresent(String.self, forKey: .unsubscribeDetectedAt)
    }
    enum CodingKeys: String, CodingKey {
        case app, revenue, store
        case subscriberID = "subscriber_id", storeTransactionID = "store_transaction_identifier"
        case productIdentifier = "product_identifier", productDisplayName = "product_display_name"
        case purchaseDate = "purchase_date", expiresDate = "expires_date"
        case subscriberCountryCode = "subscriber_country_code", isSandbox = "is_sandbox"
        case isTrialPeriod = "is_trial_period", isTrialConversion = "is_trial_conversion", isRenewal = "is_renewal"
        case ownershipType = "ownership_type", wasRefunded = "was_refunded", unsubscribeDetectedAt = "unsubscribe_detected_at"
    }
}
