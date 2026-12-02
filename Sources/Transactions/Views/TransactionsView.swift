// Created by Tyler Hillsman on 12/02/26.
import SwiftUI
import TransactionsCore

struct TransactionsView: View {
    @Bindable var model: AppModel
    var openWindow: () -> Void
    var inWindow = false
    var body: some View {
        VStack(spacing: 0) {
            if !inWindow { header }
            if !model.hasSession && model.loadedCount == 0 { WelcomeView(model: model) }
            else {
                FilterBar(model: model, inWindow: inWindow)
                if let error = model.errorMessage { errorBanner(error) }
                if model.sections.isEmpty {
                    ContentUnavailableView {
                        Label(model.isFetching || model.isLoadingHistory ? "Finding transactions" : "No matching transactions", systemImage: "arrow.left.arrow.right")
                    } description: {
                        Text(model.isLoadingHistory ? "Reading older transactions in your selected date range." : "Try a different date range or reset your filters.")
                    } actions: {
                        if model.isFetching || model.isLoadingHistory { ProgressView().controlSize(.small) }
                        else { Button("Reset Filters") { model.filters = TransactionFilters() } }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    transactionList
                }
                footer
            }
        }
        .frame(minWidth: 500, minHeight: 580)
        .background(.background)
        .sheet(isPresented: presentation(\.showingDateRange)) { DateRangeView(model: model) }
        .sheet(isPresented: presentation(\.showingPriceRange)) { PriceRangeView(model: model) }
    }
    private func presentation(_ flag: ReferenceWritableKeyPath<AppModel, Bool>) -> Binding<Bool> {
        Binding(get: { model.inWindow == inWindow && model[keyPath: flag] }, set: { model[keyPath: flag] = $0 })
    }
    private var header: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Transactions").font(.title2.bold())
                if model.isDemo { Text("Demo data").font(.caption).foregroundStyle(.secondary) }
            }
            .help("Drag to open Transactions in a window")
            Spacer()
            Button("Refresh", systemImage: "arrow.clockwise") { Task { await model.refresh() } }
                .labelStyle(.iconOnly).keyboardShortcut("r").help("Refresh transactions (⌘R)")
                .disabled(model.isFetching || !model.hasSession)
            Button("Open Window", systemImage: "rectangle.on.rectangle") { openWindow() }
                .labelStyle(.iconOnly).help("Open in a regular window, or drag the popover out of the menu bar")
            Menu("More", systemImage: "ellipsis.circle") {
                Button("Settings…", systemImage: "gearshape") { model.openSettings() }.keyboardShortcut(",")
                Button("Reset Filters", systemImage: "line.3.horizontal.decrease.circle") { model.filters = TransactionFilters() }
                Divider()
                Link("Transactions on GitHub", destination: URL(string: "https://github.com/thillsman/Transactions")!)
                Button("Quit Transactions") { NSApplication.shared.terminate(nil) }.keyboardShortcut("q")
            }.menuStyle(.borderlessButton).fixedSize().labelStyle(.iconOnly)
        }
        .buttonStyle(.borderless)
        .padding(16)
    }
    private var transactionList: some View {
        List {
            ForEach(model.sections) { section in
                Section {
                    ForEach(section.transactions) { transaction in
                        TransactionRow(transaction: transaction, versionLabel: model.versionLabel(for: transaction), demo: model.isDemo)
                            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                            .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
                    }
                } header: {
                    HStack {
                        Text(dayLabel(section.day))
                        Spacer()
                        Text(section.total, format: .currency(code: "USD")).monospacedDigit()
                            .help("Sum of loaded matching purchase amounts in USD")
                    }.font(.caption.weight(.semibold)).foregroundStyle(.secondary).textCase(nil)
                }
            }
            if !model.rangeComplete {
                HStack {
                    if model.isLoadingHistory { ProgressView().controlSize(.small) }
                    Text(model.isLoadingHistory ? "Reading the rest of this date range…" : "This date range is incomplete.")
                        .font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    if !model.isLoadingHistory { Button("Retry") { Task { await model.refresh() } } }
                }.listRowSeparator(.hidden)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }
    private var footer: some View {
        VStack(alignment: .leading, spacing: 5) {
            if model.checkingVersions || model.unresolvedVersions > 0 {
                HStack(spacing: 6) {
                    if model.checkingVersions { ProgressView().controlSize(.mini) }
                    Text("\(model.unresolvedVersions) customer versions still to check")
                    if model.versionErrorCount > 0 { Text("· \(model.versionErrorCount) will retry").foregroundStyle(.orange) }
                }.font(.caption2).foregroundStyle(.secondary)
            }
            HStack(spacing: 6) {
                Image(systemName: model.online ? "circle.fill" : "wifi.slash")
                    .font(.caption2).foregroundStyle(model.online ? .green : .orange)
                    .accessibilityLabel(model.online ? "Online" : "Offline")
                Text(model.online ? "Every 30s" : "Offline")
                Spacer()
                Text("\(model.visibleCount) shown").monospacedDigit()
                if let date = model.lastUpdated {
                    TimelineView(.periodic(from: .now, by: 15)) { _ in
                        Text(date.timeIntervalSinceNow > -1 ? "Updated just now" : "Updated \(date.formatted(.relative(presentation: .numeric, unitsStyle: .abbreviated)))")
                            .help("Last successful refresh: \(date.formatted())")
                    }
                    .foregroundStyle(.secondary)
                }
                if model.isFetching { ProgressView().controlSize(.mini) }
            }.font(.caption)
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .background(.bar)
    }
    private func errorBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle").foregroundStyle(.orange)
            Text(message).font(.caption).textSelection(.enabled)
            Spacer()
            if !model.hasSession { Button("Reconnect…") { model.openDashboardSignIn() } }
        }.padding(.horizontal, 16).padding(.vertical, 8).background(.orange.opacity(0.08))
    }
    private func dayLabel(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date) { return "Today" }
        if Calendar.current.isDateInYesterday(date) { return "Yesterday" }
        return date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())
    }
}
