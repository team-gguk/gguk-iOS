import Domain
import Foundation
import Networking

public struct AccountRepositoryImpl: AccountRepository {
    private let client: HTTPClient

    public init(client: HTTPClient) {
        self.client = client
    }

    public func link(_ credential: SocialCredential) async throws -> LinkedIdentity {
        let dto = try await send(AccountAPI.link(SocialCredentialRequestDTO(credential)))
        guard let identity = dto.toDomain() else { throw DomainError.unknown }
        return identity
    }

    public func unlink(_ provider: SocialProvider) async throws {
        do {
            _ = try await client.request(AccountAPI.unlink(provider: provider.rawValue))
        } catch let error as NetworkError {
            // 이미 끊긴 수단(다른 기기에서 먼저 해제 등)은 원하던 결과에 이미 도달한 것 — 성공으로 본다.
            // 호출측(UnlinkIdentityUseCase)이 프로필을 다시 받아 화면을 맞춘다.
            if error.errorCode == "IDENTITY_NOT_FOUND" { return }
            throw Self.mapToDomain(error)
        }
    }

    public func withdraw() async throws {
        _ = try await send(AccountAPI.withdraw())
    }

    private func send<T>(_ endpoint: Endpoint<T>) async throws -> T {
        do {
            return try await client.request(endpoint)
        } catch let error as NetworkError {
            throw Self.mapToDomain(error)
        }
    }

    static func mapToDomain(_ error: NetworkError) -> Error {
        if case .cancelled = error { return CancellationError() }
        if error.isNetworkUnavailable { return DomainError.networkUnavailable }

        switch error.errorCode {
        case "IDENTITY_ALREADY_LINKED": return DomainError.identityAlreadyLinked
        case "PROVIDER_ALREADY_LINKED": return DomainError.providerAlreadyLinked
        case "LAST_IDENTITY": return DomainError.lastIdentity
        case "INVALID_SOCIAL_TOKEN": return DomainError.invalidSocialToken
        case "PROVIDER_UNAVAILABLE": return DomainError.providerUnavailable
        case "GGUK_SESSION_REQUIRED": return DomainError.sessionExpired
        case "VALIDATION_ERROR", "SOCIAL_LOGIN_REQUIRED":
            // 화면이 회복할 길이 없는 계약 위반 — unknown 으로 보내되 원인 추적용 로그는 남긴다.
            error.logUntranslated()
            return DomainError.unknown
        default: break
        }

        switch error.statusCode {
        case 401: return error.unauthorizedReason
        case 502: return DomainError.providerUnavailable
        case 400, 404, 409: return DomainError.unknown
        default:
            error.logUntranslated()
            return DomainError.unknown
        }
    }
}
