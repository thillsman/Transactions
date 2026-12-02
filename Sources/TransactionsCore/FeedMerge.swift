// Created by Tyler Hillsman on 12/02/26.
import Foundation

public enum FeedMerge {
    public static func merge(_ existing: [RevenueTransaction], _ incoming: [RevenueTransaction]) -> [RevenueTransaction] {
        var values = Dictionary(existing.map { ($0.id, $0) }, uniquingKeysWith: { _, new in new })
        for item in incoming { values[item.id] = item }
        return values.values.sorted {
            if $0.purchasedAt == $1.purchasedAt { return $0.id < $1.id }
            return $0.purchasedAt > $1.purchasedAt
        }
    }
}
