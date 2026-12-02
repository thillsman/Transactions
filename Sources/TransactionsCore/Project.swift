// Created by Tyler Hillsman on 12/02/26.
import Foundation

public struct Project: Codable, Identifiable, Sendable, Hashable {
    public let id: String
    public let name: String
    public let iconURL: URL?
    public var dashboardID: String { id.hasPrefix("proj") ? String(id.dropFirst(4)) : id }
    public init(id: String, name: String, iconURL: URL? = nil) {
        self.id = id; self.name = name; self.iconURL = iconURL
    }
    enum CodingKeys: String, CodingKey { case id, name; case iconURL = "icon_url" }
}
