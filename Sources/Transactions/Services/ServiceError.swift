// Created by Tyler Hillsman on 12/02/26.
import Foundation

enum ServiceError: Error, LocalizedError {
    case authentication, rateLimited(Int), message(String)
    var errorDescription: String? {
        switch self {
        case .authentication: "Connect your RevenueCat dashboard to continue."
        case .rateLimited(let seconds): "RevenueCat asked us to wait. Retrying in \(seconds) seconds."
        case .message(let message): message
        }
    }
}
