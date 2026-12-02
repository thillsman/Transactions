// Created by Tyler Hillsman on 12/02/26.
import Foundation
import Testing
@testable import TransactionsCore
@testable import Transactions

@MainActor struct AppModelTests {
    private func page(id: String, milliseconds: Int64? = nil) throws -> FeedPage {
        let now = Date()
        let ms = milliseconds ?? Int64(now.timeIntervalSince1970 * 1000)
        let json = """
        {"first_purchase_ms":\(ms),"last_purchase_ms":\(ms),"transactions":[{
        "app":{"id":"demo","name":"Demo"},"subscriber_id":"demo-customer","store_transaction_identifier":"\(id)",
        "product_identifier":"monthly","purchase_date":"\(ISO8601DateFormatter().string(from: now))",
        "expires_date":"2027-01-01T00:00:00Z","revenue":2.99,"store":"App Store","subscriber_country_code":"US",
        "is_sandbox":false,"is_trial_period":false,"is_trial_conversion":false,"is_renewal":true,"was_refunded":false}]
        }
        """
        return try JSONDecoder().decode(FeedPage.self, from: Data(json.utf8))
    }
    @Test func emptyAccountCompletesItsDateRange() async throws {
        let empty = try JSONDecoder().decode(FeedPage.self, from: Data("{\"transactions\":[]}".utf8))
        let feed = ScriptedFeed(pages: [empty])
        let model = AppModel(defaults: UserDefaults(suiteName: UUID().uuidString)!, feed: feed)
        defer { model.stop() }
        model.hasSession = true
        await model.refresh()
        #expect(model.rangeComplete)
        #expect(model.loadedCount == 0)
        #expect(!model.isFetching)
    }
    @Test func concurrentRefreshesDoNotOverlapRequests() async throws {
        let feed = ScriptedFeed(pages: [try page(id: "first")], delay: .milliseconds(60))
        let model = AppModel(defaults: UserDefaults(suiteName: UUID().uuidString)!, feed: feed)
        defer { model.stop() }
        model.hasSession = true
        async let first: Void = model.refresh()
        async let second: Void = model.refresh()
        _ = await (first, second)
        try await Task.sleep(for: .milliseconds(150))
        #expect(await feed.maximumConcurrentRequests == 1)
        #expect(model.visibleCount == 1)
    }
    @Test func savedVersionFilterStartsEnrichmentAfterRelaunch() async throws {
        let suite = "TransactionsTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        var filters = TransactionFilters(); filters.versions = ["2.1"]
        defaults.set(try JSONEncoder().encode(filters), forKey: "filters.v1")
        let model = AppModel(defaults: defaults, feed: ScriptedFeed(pages: [try page(id: "saved-version")]))
        defer { model.stop() }
        model.hasSession = true
        await model.refresh()
        try await Task.sleep(for: .milliseconds(150))
        #expect(model.visibleCount == 1)
        #expect(model.availableVersions.contains("2.1"))
    }
    @Test func failedRefreshKeepsExistingRows() async throws {
        let feed = ScriptedFeed(pages: [try page(id: "first")])
        let model = AppModel(defaults: UserDefaults(suiteName: UUID().uuidString)!, feed: feed)
        defer { model.stop() }
        model.hasSession = true
        await model.refresh()
        try await Task.sleep(for: .milliseconds(50))
        await feed.setFailure()
        await model.refresh()
        #expect(model.loadedCount == 1)
        #expect(model.visibleCount == 1)
        #expect(model.errorMessage != nil)
        #expect(model.nextAttempt != nil)
    }
    @Test func catchupStopsWhenTheServerRepeatsItsCursor() async throws {
        let feed = RepeatingCatchupFeed(original: try page(id: "existing"), repeated: try page(id: "new"))
        let model = AppModel(defaults: UserDefaults(suiteName: UUID().uuidString)!, feed: feed)
        defer { model.stop() }
        model.hasSession = true
        await model.refresh()
        try await Task.sleep(for: .milliseconds(50))
        await feed.beginCatchup()
        await model.refresh()
        #expect(await feed.catchupRequests == 2)
        #expect(model.loadedCount == 2)
        #expect(model.errorMessage?.contains("pagination boundary") == true)
        #expect(!model.isFetching)
    }
}

private actor RepeatingCatchupFeed: TransactionFeed {
    let original: FeedPage
    let repeated: FeedPage
    private var catchingUp = false
    var catchupRequests = 0
    init(original: FeedPage, repeated: FeedPage) { self.original = original; self.repeated = repeated }
    func beginCatchup() { catchingUp = true }
    func page(before: Int64?, sandbox: Bool) async throws -> FeedPage {
        if catchingUp {
            catchupRequests += 1
            guard catchupRequests < 10 else { throw ServiceError.message("Test request limit") }
            return repeated
        }
        if before == nil { return original }
        return try JSONDecoder().decode(FeedPage.self, from: Data("{\"transactions\":[]}".utf8))
    }
    func version(project: String, customer: String) async throws -> CustomerVersion { .init(lastSeenAppVersion: nil, lastSeenMobileApp: nil) }
}

private actor ScriptedFeed: TransactionFeed {
    var maximumConcurrentRequests = 0
    private var concurrent = 0
    private var pages: [FeedPage]
    private let delay: Duration
    private var fails = false
    init(pages: [FeedPage], delay: Duration = .zero) { self.pages = pages; self.delay = delay }
    func setFailure() { fails = true }
    func page(before: Int64?, sandbox: Bool) async throws -> FeedPage {
        concurrent += 1; maximumConcurrentRequests = max(maximumConcurrentRequests, concurrent)
        defer { concurrent -= 1 }
        if delay != .zero { try await Task.sleep(for: delay) }
        if fails { throw ServiceError.message("Test network failure") }
        if before != nil { return try JSONDecoder().decode(FeedPage.self, from: Data("{\"transactions\":[]}".utf8)) }
        if pages.count > 1 { return pages.removeFirst() }
        return pages[0]
    }
    func version(project: String, customer: String) async throws -> CustomerVersion {
        try JSONDecoder().decode(CustomerVersion.self, from: Data("{\"last_seen_app_version\":\"2.1\"}".utf8))
    }
}
