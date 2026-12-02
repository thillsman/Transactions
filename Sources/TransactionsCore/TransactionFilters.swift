// Created by Tyler Hillsman on 12/02/26.
import Foundation

public struct TransactionFilters: Codable, Sendable, Equatable {
    public var projectID = ""
    public var mobileAppID = ""
    public var sandbox = false
    public var statuses: Set<TransactionStatus> = []
    public var paidOnly = false
    public var excludeFamily = false
    public var date: DatePreset = .today
    public var customStart = Calendar.current.startOfDay(for: Date())
    public var customEnd = Date()
    public var countries: Set<String> = []
    public var stores: Set<String> = []
    public var price: PricePreset = .all
    public var minimumPrice = ""
    public var maximumPrice = ""
    public var versions: Set<String> = []
    public var search = ""
    public init() {}
    public func bounds(now: Date = Date(), calendar: Calendar = .current) -> (start: Date, end: Date) {
        if date == .custom {
            let start = calendar.startOfDay(for: min(customStart, customEnd))
            let end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: max(customStart, customEnd)))!
            return (start, end)
        }
        let end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))!
        let start = calendar.date(byAdding: .day, value: -(date.days - 1), to: calendar.startOfDay(for: now))!
        return (start, end)
    }
    public func matches(_ transaction: RevenueTransaction, version: CustomerVersion?, versionResolved: Bool, now: Date = Date()) -> Bool {
        let t = transaction
        if !projectID.isEmpty && t.app.dashboardID != projectID { return false }
        if t.isSandbox != sandbox { return false }
        if paidOnly && t.price <= 0 { return false }
        if excludeFamily && t.isFamily { return false }
        if !statuses.isEmpty && !statuses.contains(where: t.matchesStatus) { return false }
        let range = bounds(now: now)
        if t.purchasedAt < range.start || t.purchasedAt >= range.end { return false }
        if !countries.isEmpty && !countries.contains(t.subscriberCountryCode?.uppercased() ?? "Unknown") { return false }
        if !stores.isEmpty && !stores.contains(Self.normalizedStore(t.store)) { return false }
        if !price.matches(t.price, minimum: Decimal(string: minimumPrice, locale: Locale(identifier: "en_US_POSIX")), maximum: Decimal(string: maximumPrice, locale: Locale(identifier: "en_US_POSIX"))) { return false }
        if !mobileAppID.isEmpty && (!versionResolved || version?.lastSeenMobileApp?.id != mobileAppID) { return false }
        if !versions.isEmpty {
            guard versionResolved else { return false }
            let value = version?.lastSeenAppVersion.flatMap { $0.isEmpty ? nil : $0 } ?? "Unknown"
            if !versions.contains(value) { return false }
        }
        if !search.isEmpty {
            let text = [t.title, t.productIdentifier, t.app.name, t.subscriberID, t.storeTransactionID, t.store].joined(separator: " ")
            if !text.localizedStandardContains(search) { return false }
        }
        return true
    }
    public static let storeNames = ["App Store", "Play Store", "Amazon", "Galaxy Store", "Stripe", "RevenueCat", "Other"]
    public static func normalizedStore(_ value: String) -> String {
        switch value.lowercased().replacingOccurrences(of: "_", with: " ") {
        case "app store", "mac app store": "App Store"
        case "play store", "google play store", "google play": "Play Store"
        case "amazon", "amazon appstore": "Amazon"
        case "galaxy store", "samsung galaxy": "Galaxy Store"
        case "stripe": "Stripe"
        case "revenuecat", "rc billing", "rcbilling", "revenuecat billing", "web billing": "RevenueCat"
        default: "Other"
        }
    }
}
