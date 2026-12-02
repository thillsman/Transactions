// Created by Tyler Hillsman on 12/02/26.
import Foundation

public struct CustomerVersion: Codable, Sendable, Equatable {
    public let lastSeenAppVersion: String?
    public let lastSeenMobileApp: MobileApp?
    public struct MobileApp: Codable, Sendable, Equatable {
        public let id: String
        public let name: String?
    }
    enum CodingKeys: String, CodingKey {
        case lastSeenAppVersion = "last_seen_app_version", lastSeenMobileApp = "last_seen_mobile_app"
    }
}
