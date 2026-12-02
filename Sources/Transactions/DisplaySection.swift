// Created by Tyler Hillsman on 12/02/26.
import Foundation
import TransactionsCore

struct DisplaySection: Identifiable {
    let day: Date
    let transactions: [RevenueTransaction]
    var id: Date { day }
    var total: Decimal { transactions.reduce(0) { $0 + $1.price } }
}
