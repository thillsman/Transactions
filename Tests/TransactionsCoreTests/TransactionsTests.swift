// Created by Tyler Hillsman on 12/02/26.
import Foundation
import Testing
@testable import TransactionsCore

struct TransactionsTests {
    private func transaction(_ overrides: [String: Any] = [:]) throws -> RevenueTransaction {
        var json: [String: Any] = [
            "app": ["id": "demo", "name": "Demo"], "subscriber_id": "customer /?#%é",
            "store_transaction_identifier": "tx-1", "product_identifier": "annual", "product_display_name": "Pro Annual",
            "purchase_date": "2026-12-02T12:30:00Z", "expires_date": "2027-12-02T12:30:00Z", "revenue": 19.99,
            "store": "App Store", "subscriber_country_code": "US", "is_sandbox": false,
            "is_trial_period": false, "is_trial_conversion": false, "is_renewal": false,
            "ownership_type": "PURCHASED", "was_refunded": false, "unsubscribe_detected_at": NSNull()
        ]
        json.merge(overrides) { _, new in new }
        return try JSONDecoder().decode(RevenueTransaction.self, from: JSONSerialization.data(withJSONObject: json))
    }
    @Test func pricesHaveDisjointBoundaries() {
        for (value, expected) in [("0", PricePreset.free), ("0.01", .underTen), ("9.99", .underTen), ("10", .tenToFifty), ("49.99", .tenToFifty), ("50", .fiftyToHundred), ("99.99", .fiftyToHundred), ("100", .hundredPlus)] {
            let matching = PricePreset.allCases.filter { $0 != .all && $0 != .custom && $0.matches(Decimal(string: value)!, minimum: nil, maximum: nil) }
            #expect(matching == [expected])
        }
        #expect(PricePreset.custom.matches(10, minimum: 10, maximum: 10))
    }
    @Test func customDatesIncludeWholeEndDateAcrossDST() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Chicago")!
        var filters = TransactionFilters()
        filters.date = .custom
        filters.customStart = calendar.date(from: DateComponents(year: 2026, month: 11, day: 1))!
        filters.customEnd = filters.customStart
        let bounds = filters.bounds(calendar: calendar)
        #expect(bounds.end.timeIntervalSince(bounds.start) == 25 * 3600)
    }
    @Test func presetsFollowLocalCalendar() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Chicago")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 11))!
        var filters = TransactionFilters(); filters.date = .week
        let bounds = filters.bounds(now: now, calendar: calendar)
        #expect(calendar.component(.day, from: bounds.start) == 26)
        #expect(calendar.component(.day, from: bounds.end) == 3)
    }
    @Test func mergeUpdatesDuplicatesAndKeepsStableIdentity() throws {
        let old = try transaction()
        let updated = try transaction(["was_refunded": true])
        let newer = try transaction(["store_transaction_identifier": "tx-2", "purchase_date": "2026-12-02T12:31:00.100Z"])
        let merged = FeedMerge.merge([old], [updated, newer, newer])
        #expect(merged.count == 2)
        #expect(merged.first?.id == newer.id)
        #expect(merged.last?.wasRefunded == true)
        #expect(old.id == updated.id)
    }
    @Test func customerURLContainsOneEncodedCustomerPathComponent() throws {
        let transaction = try transaction()
        #expect(transaction.customerURL.host == "app.revenuecat.com")
        #expect(transaction.customerURL.query == nil)
        #expect(transaction.customerURL.fragment == nil)
        #expect(transaction.customerURL.absoluteString.contains("customer%20%2F%3F%23%25%C3%A9"))
    }
    @Test func cancelledTrialsStillMatchTrialFilter() throws {
        let trial = try transaction(["is_trial_period": true, "unsubscribe_detected_at": "2026-12-02T13:00:00Z", "revenue": 0])
        #expect(trial.status == .cancelled)
        #expect(trial.matchesStatus(.trial))
        #expect(trial.matchesStatus(.cancelled))
        #expect(!trial.matchesStatus(.newSubscription))
    }
    @Test func unresolvedVersionDoesNotMatchUnknown() throws {
        let transaction = try transaction()
        let now = transaction.purchasedAt
        var filters = TransactionFilters(); filters.versions = ["Unknown"]
        #expect(!filters.matches(transaction, version: nil, versionResolved: false, now: now))
        #expect(filters.matches(transaction, version: nil, versionResolved: true, now: now))
        let known = try JSONDecoder().decode(CustomerVersion.self, from: Data("{\"last_seen_app_version\":\"2.1.0\"}".utf8))
        #expect(!filters.matches(transaction, version: known, versionResolved: true, now: now))
        filters.versions = ["2.1.0"]
        #expect(filters.matches(transaction, version: known, versionResolved: true, now: now))
    }
    @Test func filtersCombineAcrossGroups() throws {
        let transaction = try transaction(["is_renewal": true])
        var filters = TransactionFilters()
        filters.statuses = [.renewal, .conversion]; filters.countries = ["US"]; filters.stores = ["App Store"]
        filters.price = .tenToFifty; filters.paidOnly = true; filters.search = "annual"
        #expect(filters.matches(transaction, version: nil, versionResolved: false, now: transaction.purchasedAt))
        filters.sandbox = true
        #expect(!filters.matches(transaction, version: nil, versionResolved: false, now: transaction.purchasedAt))
        filters.sandbox = false; filters.countries = ["AU"]
        #expect(!filters.matches(transaction, version: nil, versionResolved: false, now: transaction.purchasedAt))
    }
    @Test func allFiltersRoundTripForPersistence() throws {
        var filters = TransactionFilters()
        filters.projectID = "demo"; filters.mobileAppID = "app_demo"; filters.sandbox = true
        filters.statuses = [.trial, .conversion]; filters.paidOnly = true; filters.excludeFamily = true
        filters.date = .custom; filters.customStart = .distantPast; filters.customEnd = .distantFuture
        filters.countries = ["US", "GB"]; filters.stores = ["Stripe", "Other"]
        filters.price = .custom; filters.minimumPrice = "1.50"; filters.maximumPrice = "99.99"
        filters.versions = ["2.1", "Unknown"]; filters.search = "monthly"
        let decoded = try JSONDecoder().decode(TransactionFilters.self, from: JSONEncoder().encode(filters))
        #expect(decoded == filters)
    }
    @Test func pricesRemainExactDecimals() throws {
        let a = try transaction(["revenue": NSDecimalNumber(string: "0.1")])
        let b = try transaction(["revenue": NSDecimalNumber(string: "0.2"), "store_transaction_identifier": "tx-2"])
        #expect(a.price + b.price == Decimal(string: "0.3"))
    }
    @Test func invalidTimestampFailsInsteadOfInventingADate() {
        #expect(throws: (any Error).self) { try transaction(["purchase_date": "not-a-timestamp"]) }
    }
    @Test func regionShortcutsHaveExpectedCountries() {
        #expect(CountryRegion.northAmerica.codes.contains("US"))
        #expect(CountryRegion.latinAmerica.codes.contains("MX"))
        #expect(CountryRegion.europe.codes.contains("GB"))
        #expect(CountryRegion.asia.codes.contains("JP"))
        #expect(CountryRegion.africa.codes.contains("ZA"))
        #expect(CountryRegion.oceania.codes.contains("AU"))
    }
}
