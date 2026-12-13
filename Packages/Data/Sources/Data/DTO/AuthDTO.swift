import Foundation

struct AuthTokenPairDTO: Decodable, Sendable, Equatable {
    let accessToken: String
    let refreshToken: String
    let accessExpiresAt: Date
    let refreshExpiresAt: Date

    func toTokens() -> AuthTokens {
        AuthTokens(
            accessToken: accessToken,
            refreshToken: refreshToken,
            accessExpiresAt: accessExpiresAt,
            refreshExpiresAt: refreshExpiresAt
        )
    }
}

struct RefreshRequestDTO: Encodable, Sendable, Equatable {
    let refreshToken: String
}
