// Created by Tyler Hillsman on 12/02/26.
import Foundation
import TransactionsCore

enum DemoData {
    static func transactions() -> [RevenueTransaction] {
        let products = ["Pro Annual", "Pro Monthly", "Lifetime", "Pro Annual", "Pro Monthly", "Pro Annual", "Pro Monthly", "Lifetime", "Pro Annual"]
        let prices = [0.0, 2.99, 29.99, 19.99, 2.99, 0.0, 2.99, 29.99, 19.99]
        let countries = ["US", "GB", "DE", "AU", "US", "CA", "JP", "FR", "US"]
        return products.enumerated().compactMap { index, product in
            let timer = [1, 4, 6].contains(index)
            let date = Date().addingTimeInterval(-Double([60, 180, 420, 720, 1200, 1800, 2400, 3600, 5400][index]))
            let transaction: [String: Any] = [
                "app": ["id": timer ? "demo_copper_timer" : "demo_paper_finch", "name": timer ? "Copper Timer" : "Paper Finch"],
                "subscriber_id": "demo-customer-\(index + 1)", "store_transaction_identifier": "demo-transaction-\(index + 1)",
                "product_identifier": "demo.\(index)", "product_display_name": product,
                "purchase_date": ISO8601DateFormatter().string(from: date),
                "expires_date": product == "Lifetime" ? NSNull() : ISO8601DateFormatter().string(from: date.addingTimeInterval(86400 * 30)),
                "revenue": prices[index], "store": index == 6 ? "Play Store" : "App Store", "subscriber_country_code": countries[index],
                "is_sandbox": false, "is_trial_period": prices[index] == 0, "is_trial_conversion": index == 3,
                "is_renewal": index == 1 || index == 4 || index == 6, "ownership_type": "PURCHASED",
                "was_refunded": false, "unsubscribe_detected_at": NSNull()
            ]
            guard let data = try? JSONSerialization.data(withJSONObject: transaction) else { return nil }
            return try? JSONDecoder().decode(RevenueTransaction.self, from: data)
        }
    }
}
