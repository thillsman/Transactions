// Created by Tyler Hillsman on 12/02/26.
import Foundation
import Observation
import Network
import TransactionsCore

@MainActor @Observable
final class AppModel {
    var filters: TransactionFilters {
        didSet {
            if !isDemo, let data = try? JSONEncoder().encode(filters) { defaults.set(data, forKey: "filters.v1") }
            filtersDidChange()
            rebuild()
            filterTask?.cancel()
            filterTask = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(350))
                guard !Task.isCancelled, let self else { return }
                if oldValue.sandbox != self.filters.sandbox || oldValue.bounds().end != self.filters.bounds().end {
                    self.resetSource()
                    await self.refresh()
                } else { self.ensureRange() }
                if !self.filters.versions.isEmpty || !self.filters.mobileAppID.isEmpty { self.requestVersions() }
            }
        }
    }
    var cliPath: String { didSet { if !isDemo { defaults.set(cliPath, forKey: "cliPath") } } }
    var cliLocation: String?
    var cliAuthenticated = false
    var cliBusy = false
    var hasSession = false
    var isFetching = false
    var isLoadingHistory = false
    var lastUpdated: Date?
    var nextAttempt: Date?
    var errorMessage: String?
    var setupMessage: String?
    var online = true
    var projects: [Project] = [] { didSet { filtersDidChange() } }
    var sections: [DisplaySection] = []
    var visibleCount = 0
    var loadedCount = 0
    var rangeComplete = false
    var checkingVersions = false
    var versionErrorCount = 0
    var unresolvedVersionCount = 0
    var availableVersions: [String] = []
    var availableMobileApps: [CustomerVersion.MobileApp] = []
    @ObservationIgnored var prepareForExtendedInteraction: () -> Void = {}
    @ObservationIgnored var filtersDidChange: () -> Void = {}
    @ObservationIgnored var menuBarVisibilityDidChange: () -> Void = {}
    var showMenuBarIcon: Bool { didSet { if !isDemo { defaults.set(showMenuBarIcon, forKey: "showMenuBarIcon") }; menuBarVisibilityDidChange() } }
    @ObservationIgnored var openSettings: () -> Void = {}
    @ObservationIgnored var openDashboardSignIn: () -> Void = {}
    var inWindow = false
    var showingCountries = false
    var showingVersions = false
    var showingDateRange = false
    var showingPriceRange = false
    let isDemo: Bool
    @ObservationIgnored private let feed: any TransactionFeed
    @ObservationIgnored private var feedOwner: UUID?
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var transactions: [RevenueTransaction] = []
    @ObservationIgnored private var versions: [String: CustomerVersion] = [:]
    @ObservationIgnored private var versionTimes: [String: Date] = [:]
    @ObservationIgnored private var failedVersions: [String: Date] = [:]
    @ObservationIgnored private var cursor: Int64?
    @ObservationIgnored private var exhausted = false
    @ObservationIgnored private var generation = UUID()
    @ObservationIgnored private var pollTask: Task<Void, Never>?
    @ObservationIgnored private var filterTask: Task<Void, Never>?
    @ObservationIgnored private var historyTask: Task<Void, Never>?
    @ObservationIgnored private var versionTask: Task<Void, Never>?
    @ObservationIgnored private var pendingRefresh = false
    @ObservationIgnored private var versionsRequested = false
    @ObservationIgnored private var failures = 0
    @ObservationIgnored private let monitor = NWPathMonitor()

    init(demo: Bool = false, defaults: UserDefaults = .standard, feed: any TransactionFeed = FeedClient()) {
        self.isDemo = demo
        self.feed = feed
        self.defaults = defaults
        showMenuBarIcon = defaults.object(forKey: "showMenuBarIcon") as? Bool ?? true
        if !demo, let saved = defaults.data(forKey: "filters.v1"), let value = try? JSONDecoder().decode(TransactionFilters.self, from: saved) {
            filters = value
        } else { filters = TransactionFilters() }
        cliPath = demo ? "" : defaults.string(forKey: "cliPath") ?? ""
        versionsRequested = !filters.versions.isEmpty || !filters.mobileAppID.isEmpty
    }
    func start() {
        guard pollTask == nil else { return }
        if isDemo {
            transactions = DemoData.transactions()
            hasSession = true; cliAuthenticated = true; cliLocation = "/opt/homebrew/bin/rc"
            projects = Array(Set(transactions.map(\.app))).sorted { $0.name < $1.name }
            for (index, transaction) in transactions.enumerated() {
                let version = transaction.app.dashboardID == "demo_copper_timer" ? "1.3.0" : (index % 3 == 0 ? "2.4.0" : "2.3.1")
                let data = Data("{\"last_seen_app_version\":\"\(version)\",\"last_seen_mobile_app\":{\"id\":\"\(transaction.app.dashboardID)\",\"name\":\"\(transaction.app.name)\"}}".utf8)
                versions[transaction.customerKey] = try? JSONDecoder().decode(CustomerVersion.self, from: data)
                versionTimes[transaction.customerKey] = Date()
            }
            exhausted = true; rangeComplete = true; lastUpdated = Date(); rebuild()
            return
        }
        monitor.pathUpdateHandler = { [weak self] path in
            let connected = path.status == .satisfied
            Task { @MainActor [weak self] in
                guard let self else { return }
                let reconnect = !self.online && connected
                self.online = connected
                if reconnect { await self.refresh() }
            }
        }
        monitor.start(queue: DispatchQueue(label: "com.tylerhillsman.Transactions.network"))
        pollTask = Task { [weak self] in
            await self?.checkCLI()
            self?.hasSession = (try? SessionVault.read()) != nil
            if self?.hasSession == false, let pending = try? SessionVault.read(account: "pending-session") {
                do {
                    try await DashboardAPI().verify(sessionToken: pending)
                    try SessionVault.finishConnecting(pending)
                    self?.hasSession = true
                } catch { self?.setupMessage = "Your previous sign-in could not be verified. Connect the dashboard to try again." }
            }
            await self?.refresh()
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(30))
                guard !Task.isCancelled else { break }
                await self?.refresh()
            }
        }
    }
    func checkCLI() async {
        guard !isDemo else { return }
        let cli = RevenueCatCLI(customPath: cliPath)
        cliLocation = cli.executable?.path
        do {
            cliAuthenticated = try await cli.authenticated()
            if cliAuthenticated { projects = try await cli.projects() }
        } catch { cliAuthenticated = false }
    }
    func installCLI() async {
        guard !cliBusy else { return }
        cliBusy = true; setupMessage = "Downloading and verifying the official RevenueCat CLI…"
        defer { cliBusy = false }
        do { try await RevenueCatCLI.install(); await checkCLI(); setupMessage = "RevenueCat CLI installed." }
        catch { setupMessage = error.localizedDescription }
    }
    func loginCLI() async {
        guard !cliBusy else { return }
        cliBusy = true; setupMessage = "Finish signing in in your browser."
        defer { cliBusy = false }
        do { try await RevenueCatCLI(customPath: cliPath).login(); await checkCLI(); setupMessage = "RevenueCat CLI connected." }
        catch { setupMessage = error.localizedDescription }
    }
    func connectedDashboard() {
        hasSession = true; errorMessage = nil; failures = 0; nextAttempt = nil
        resetSource()
        Task { await refresh() }
    }
    func disconnectDashboard() {
        do {
            try SessionVault.delete()
            try SessionVault.delete(account: "pending-session")
            hasSession = false; resetSource(); errorMessage = nil
        } catch { errorMessage = error.localizedDescription }
    }
    func wake() { Task { await refresh() } }
    func refresh() async {
        guard !isDemo, hasSession, online else { return }
        if let nextAttempt, nextAttempt > Date() { return }
        guard let owner = acquireFeed() else { pendingRefresh = true; return }
        let snapshot = generation
        defer {
            releaseFeed(owner)
            if generation == snapshot {
                ensureRange()
                if versionsRequested { requestVersions() }
            }
        }
        do {
            let existingIDs = Set(transactions.map(\.id))
            var before = initialBefore()
            var previousCursor: Int64?
            var firstPage = true
            while true {
                try Task.checkCancellation()
                let page = try await feed.page(before: before, sandbox: filters.sandbox)
                guard generation == snapshot else { return }
                let overlaps = page.transactions.contains { existingIDs.contains($0.id) }
                transactions = FeedMerge.merge(transactions, page.transactions)
                if firstPage && cursor == nil { cursor = page.lastPurchaseMS }
                if page.transactions.isEmpty { exhausted = true; rangeComplete = true }
                rebuild()
                firstPage = false
                let pastStart = page.transactions.last.map { $0.purchasedAt < filters.bounds().start } ?? true
                if existingIDs.isEmpty || overlaps || pastStart || page.transactions.isEmpty { break }
                guard let next = page.lastPurchaseMS else { break }
                guard next != previousCursor else {
                    throw ServiceError.message("RevenueCat repeated a pagination boundary while catching up. Please refresh again or try a narrower date range.")
                }
                previousCursor = next
                before = next < Int64.max ? next + 1 : next
                // Catch up if more than one page arrived while asleep/offline.
            }
            lastUpdated = Date(); failures = 0; nextAttempt = nil; errorMessage = nil
        } catch is CancellationError { }
        catch { if generation == snapshot { handle(error) } }
    }
    private func acquireFeed() -> UUID? {
        guard feedOwner == nil else { return nil }
        let owner = UUID(); feedOwner = owner; isFetching = true; return owner
    }
    private func releaseFeed(_ owner: UUID) {
        guard feedOwner == owner else { return }
        feedOwner = nil; isFetching = false
        if pendingRefresh {
            pendingRefresh = false
            Task { [weak self] in await self?.refresh() }
        }
    }
    func stop() {
        pollTask?.cancel(); filterTask?.cancel(); historyTask?.cancel(); versionTask?.cancel()
        pollTask = nil; filterTask = nil; historyTask = nil; versionTask = nil
        monitor.cancel()
    }
    private func initialBefore() -> Int64? {
        let end = filters.bounds().end
        return end < Date() ? Int64(end.timeIntervalSince1970 * 1000) : nil
    }
    private func resetSource() {
        generation = UUID(); historyTask?.cancel(); versionTask?.cancel()
        historyTask = nil; versionTask = nil
        isLoadingHistory = false; checkingVersions = false
        transactions = []; cursor = nil; exhausted = false; rangeComplete = false
        pendingRefresh = hasSession; rebuild()
    }
    private func ensureRange() {
        guard !isDemo, hasSession, online, historyTask == nil else { return }
        let start = filters.bounds().start
        rangeComplete = exhausted || (transactions.last.map { $0.purchasedAt < start } ?? false)
        guard !rangeComplete, cursor != nil else { return }
        let snapshot = generation
        historyTask = Task { [weak self] in
            guard let self else { return }
            self.isLoadingHistory = true
            defer { if self.generation == snapshot { self.isLoadingHistory = false; self.historyTask = nil } }
            while !Task.isCancelled, self.generation == snapshot, self.hasSession, self.online {
                if let next = self.nextAttempt, next > Date() { break }
                if self.isFetching { try? await Task.sleep(for: .milliseconds(250)); continue }
                if self.pendingRefresh {
                    self.pendingRefresh = false
                    await self.refresh()
                    continue
                }
                let start = self.filters.bounds().start
                if self.exhausted || self.transactions.last.map({ $0.purchasedAt < start }) == true {
                    self.rangeComplete = true; break
                }
                guard let before = self.cursor else { break }
                guard let owner = self.acquireFeed() else { continue }
                do {
                    // Include the boundary millisecond again, so equal-time purchases cannot fall between pages.
                    let overlap = before < Int64.max ? before + 1 : before
                    let page = try await self.feed.page(before: overlap, sandbox: self.filters.sandbox)
                    guard self.generation == snapshot, !Task.isCancelled else { self.releaseFeed(owner); return }
                    if page.transactions.isEmpty { self.exhausted = true }
                    else if page.lastPurchaseMS == before {
                        if page.transactions.count < 100 { self.exhausted = true }
                        else {
                            throw ServiceError.message("RevenueCat repeated a full pagination boundary. The selected range is incomplete; please try a narrower range.")
                        }
                    }
                    self.cursor = page.lastPurchaseMS
                    self.transactions = FeedMerge.merge(self.transactions, page.transactions)
                    self.rebuild()
                    if self.versionsRequested { self.requestVersions() }
                } catch is CancellationError { self.releaseFeed(owner); break }
                catch { self.handle(error); self.releaseFeed(owner); break }
                self.releaseFeed(owner)
                try? await Task.sleep(for: .milliseconds(300))
            }
        }
    }
    func requestVersions() {
        versionsRequested = true
        guard !isDemo, versionTask == nil, hasSession, online else { rebuild(); return }
        if let nextAttempt, nextAttempt > Date() { return }
        let snapshot = generation
        let now = Date()
        let records = Dictionary(transactions.filter { transaction in
            let f = filters
            return (f.projectID.isEmpty || f.projectID == transaction.app.dashboardID) && transaction.isSandbox == f.sandbox && transaction.purchasedAt >= f.bounds().start
        }.map { ($0.customerKey, $0) }, uniquingKeysWith: { first, _ in first })
        let needed = records.values.filter {
            (versionTimes[$0.customerKey].map { now.timeIntervalSince($0) > 300 } ?? true) &&
            (failedVersions[$0.customerKey].map { now.timeIntervalSince($0) > 30 } ?? true)
        }
        guard !needed.isEmpty else { rebuild(); return }
        versionTask = Task { [weak self] in
            guard let self else { return }
            self.checkingVersions = true
            defer {
                if self.generation == snapshot {
                    self.checkingVersions = false; self.versionTask = nil; self.rebuild()
                    // Include rows that arrived while enrichment was running.
                    if !Task.isCancelled { self.requestVersions() }
                }
            }
            for start in stride(from: 0, to: needed.count, by: 3) {
                guard !Task.isCancelled, self.generation == snapshot else { return }
                let batch = Array(needed[start..<min(start + 3, needed.count)])
                let results = await withTaskGroup(of: VersionResult.self, returning: [VersionResult].self) { group in
                    for transaction in batch {
                        group.addTask {
                            do {
                                let value = try await self.feed.version(project: transaction.app.dashboardID, customer: transaction.subscriberID)
                                return VersionResult(key: transaction.customerKey, version: value, failure: nil)
                            } catch {
                                let failure: VersionFailure
                                switch error {
                                case ServiceError.authentication: failure = .authentication
                                case ServiceError.rateLimited(let seconds): failure = .rateLimit(seconds)
                                default: failure = .other
                                }
                                return VersionResult(key: transaction.customerKey, version: nil, failure: failure)
                            }
                        }
                    }
                    var values: [VersionResult] = []
                    for await result in group { values.append(result) }
                    return values
                }
                guard self.generation == snapshot, !Task.isCancelled else { return }
                var shouldStop = false
                for result in results {
                    if let version = result.version {
                        self.versions[result.key] = version; self.versionTimes[result.key] = Date(); self.failedVersions[result.key] = nil
                    } else {
                        self.failedVersions[result.key] = Date()
                        if case .authentication = result.failure { self.handle(ServiceError.authentication); shouldStop = true }
                        if case .rateLimit(let seconds) = result.failure { self.handle(ServiceError.rateLimited(seconds)); shouldStop = true }
                    }
                }
                self.rebuild()
                if shouldStop { return }
                try? await Task.sleep(for: .milliseconds(300))
            }
        }
    }
    func versionLabel(for transaction: RevenueTransaction) -> String? {
        guard versionsRequested || isDemo else { return nil }
        if let version = versions[transaction.customerKey] {
            return version.lastSeenAppVersion.flatMap { $0.isEmpty ? nil : $0 } ?? "Unknown version"
        }
        return failedVersions[transaction.customerKey] == nil ? "Checking version…" : "Version unavailable"
    }
    var unresolvedVersions: Int { unresolvedVersionCount }
    private func rebuild() {
        let now = Date()
        let matching = transactions.filter { filters.matches($0, version: versions[$0.customerKey], versionResolved: versionTimes[$0.customerKey] != nil, now: now) }
        let grouped = Dictionary(grouping: matching) { Calendar.current.startOfDay(for: $0.purchasedAt) }
        sections = grouped.keys.sorted(by: >).map { DisplaySection(day: $0, transactions: grouped[$0]!) }
        visibleCount = matching.count; loadedCount = transactions.count
        availableVersions = Set(transactions.compactMap { t -> String? in
            guard filters.projectID.isEmpty || t.app.dashboardID == filters.projectID,
                  filters.mobileAppID.isEmpty || versions[t.customerKey]?.lastSeenMobileApp?.id == filters.mobileAppID,
                  let version = versions[t.customerKey] else { return nil }
            return version.lastSeenAppVersion.flatMap { $0.isEmpty ? nil : $0 } ?? "Unknown"
        }).union(filters.versions).sorted { $0.compare($1, options: .numeric) == .orderedDescending }
        let apps = transactions.filter { filters.projectID.isEmpty || $0.app.dashboardID == filters.projectID }.compactMap { versions[$0.customerKey]?.lastSeenMobileApp }
        availableMobileApps = Dictionary(apps.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first }).values.sorted { ($0.name ?? $0.id) < ($1.name ?? $1.id) }
        let scopedCustomers = Set(transactions.filter {
            (filters.projectID.isEmpty || $0.app.dashboardID == filters.projectID) && $0.isSandbox == filters.sandbox && $0.purchasedAt >= filters.bounds().start
        }.map(\.customerKey))
        unresolvedVersionCount = versionsRequested ? scopedCustomers.count(where: { versions[$0] == nil }) : 0
        versionErrorCount = scopedCustomers.count(where: { failedVersions[$0] != nil })
        if projects.isEmpty { projects = Array(Set(transactions.map(\.app))).sorted { $0.name < $1.name } }
    }
    private func handle(_ error: Error) {
        failures += 1
        switch error {
        case ServiceError.authentication: hasSession = false
        case ServiceError.rateLimited(let seconds): nextAttempt = Date().addingTimeInterval(TimeInterval(seconds))
        default: nextAttempt = Date().addingTimeInterval(min(300, 30 * pow(2, Double(min(failures - 1, 4)))))
        }
        errorMessage = error.localizedDescription
    }
}

private struct VersionResult: Sendable {
    let key: String
    let version: CustomerVersion?
    let failure: VersionFailure?
}
private enum VersionFailure: Sendable { case authentication, rateLimit(Int), other }
