// Created by Tyler Hillsman on 12/02/26.
import Foundation

public enum DatePreset: String, Codable, CaseIterable, Identifiable, Sendable {
    case today = "Today", week = "Last 7 days", month = "Last 30 days", quarter = "Last 90 days", custom = "Custom Range…"
    public var id: String { rawValue }
    public var days: Int {
        switch self { case .today: 1; case .week: 7; case .month: 30; case .quarter: 90; case .custom: 1 }
    }
}
