import Foundation

public struct AuthTokens: Codable, Equatable, Sendable {
    public let accessToken: String
    public let refreshToken: String
    public let accessExpiresAt: Date
    public let refreshExpiresAt: Date

    public init(accessToken: String, refreshToken: String, accessExpiresAt: Date, refreshExpiresAt: Date) {
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.accessExpiresAt = accessExpiresAt
        self.refreshExpiresAt = refreshExpiresAt
    }

    func isAccessValid(at now: Date, leeway: TimeInterval) -> Bool {
        accessExpiresAt.timeIntervalSince(now) > leeway
    }

    func isRefreshValid(at now: Date) -> Bool {
        refreshExpiresAt > now
    }
}
