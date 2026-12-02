// Created by Tyler Hillsman on 12/02/26.
import SwiftUI
import TransactionsCore

struct TransactionRow: View {
    let transaction: RevenueTransaction
    let versionLabel: String?
    let demo: Bool
    var body: some View {
        Link(destination: transaction.customerURL) {
            HStack(spacing: 12) {
                ZStack(alignment: .bottomTrailing) {
                    appIcon
                    .frame(width: 32, height: 32).clipShape(.rect(cornerRadius: 7))
                    Text(CountryRegion.flag(transaction.subscriberCountryCode)).font(.caption)
                        .offset(x: 3, y: 3)
                }.accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 5) {
                    Text(transaction.title).font(.body.weight(.medium)).lineLimit(1).truncationMode(.middle)
                    HStack(spacing: 4) {
                        Text(transaction.app.name).lineLimit(1)
                        Text("·")
                        Text(transaction.purchasedAt, format: .relative(presentation: .numeric, unitsStyle: .narrow)).lineLimit(1).fixedSize()
                        Text("·")
                        Text(transaction.store).lineLimit(1)
                        if let versionLabel { Text("·"); Text(versionLabel).lineLimit(1) }
                    }.font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 5) {
                    Text(transaction.price == 0 ? "Free" : transaction.price.formatted(.currency(code: "USD")))
                        .font(.body.weight(.medium)).monospacedDigit()
                    Label(transaction.status.rawValue, systemImage: transaction.status.symbol)
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .foregroundStyle(statusColor)
                        .background(statusColor.opacity(0.12), in: .capsule)
                }.fixedSize()
            }
            .contentShape(.rect)
            .padding(.vertical, 3)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .environment(\.openURL, OpenURLAction { url in
            if !demo { NSWorkspace.shared.open(url) }
            return .handled
        })
        .help("\(transaction.purchasedAt.formatted()) · \(CountryRegion.countryName(transaction.subscriberCountryCode ?? "Unknown"))\nOpen customer in RevenueCat")
        .contextMenu {
            Button("Open Customer", systemImage: "arrow.up.right.square") {
                if !demo { NSWorkspace.shared.open(transaction.customerURL) }
            }
            Button("Copy Customer ID", systemImage: "person.crop.rectangle") { copy(transaction.subscriberID) }
            Button("Copy Transaction ID", systemImage: "doc.on.doc") { copy(transaction.storeTransactionID) }
            Text(transaction.purchasedAt.formatted()).font(.caption)
        }
    }
    @ViewBuilder private var appIcon: some View {
        if demo {
            let name = transaction.app.dashboardID == "demo_copper_timer" ? "CopperTimer" : "PaperFinch"
            if let url = Bundle.module.url(forResource: name, withExtension: "png", subdirectory: "DemoAssets"),
               let image = NSImage(contentsOf: url) {
                Image(nsImage: image).resizable().scaledToFit()
            }
        } else {
            AsyncImage(url: transaction.app.iconURL) { image in
                image.resizable().scaledToFit()
            } placeholder: {
                Image(systemName: "app.fill").resizable().scaledToFit().foregroundStyle(.indigo.gradient)
            }
        }
    }
    private var statusColor: Color {
        switch transaction.status {
        case .trial: .orange
        case .conversion: .indigo
        case .renewal: .green
        case .newSubscription: .blue
        case .oneTime: .purple
        case .family: .teal
        case .refund: .red
        case .cancelled: .secondary
        }
    }
    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}
