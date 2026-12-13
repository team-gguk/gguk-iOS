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
        _ = try await send(AccountAPI.unlink(provider: provider.rawValue))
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
