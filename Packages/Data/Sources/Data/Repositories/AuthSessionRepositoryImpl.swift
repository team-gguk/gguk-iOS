import Domain
import Foundation
import Networking

public struct AuthSessionRepositoryImpl: AuthSessionRepository {
    private let client: HTTPClient
    private let store: AuthTokenStore
    private let tokenProvider: AuthTokenProvider
    private let legacyToken: @Sendable () async -> String?
    private let now: @Sendable () -> Date

    public init(
        client: HTTPClient,
        store: AuthTokenStore,
        tokenProvider: AuthTokenProvider,
        legacyToken: @escaping @Sendable () async -> String?,
        now: @escaping @Sendable () -> Date = Date.init
    ) {
        self.client = client
        self.store = store
        self.tokenProvider = tokenProvider
        self.legacyToken = legacyToken
        self.now = now
    }

    public func hasSession() async -> Bool {
        store.load()?.isRefreshValid(at: now()) ?? false
    }

    public func restoreSession() async throws -> Bool {
        if await hasSession() { return true }
        guard let legacy = await legacyToken() else { return false }
        do {
            try await issue(AuthAPI.guest(bearer: legacy))
            return true
        } catch DomainError.networkUnavailable {
            throw DomainError.networkUnavailable
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            return false
        }
    }

    public func startGuest() async throws {
        let legacy = await legacyToken()
        try await issue(AuthAPI.guest(bearer: legacy))
    }

    public func signIn(with credential: SocialCredential) async throws {
        let current = store.load() == nil ? nil : await tokenProvider.token()
        try await issue(AuthAPI.login(SocialCredentialRequestDTO(credential), bearer: current))
    }

    public func signOut() async throws {
        let current = store.load() == nil ? nil : await tokenProvider.token()
        defer { store.clear() }
        guard let current else { return }
        do {
            _ = try await client.request(AuthAPI.logout(bearer: current))
        } catch let error as NetworkError {
            if error.statusCode == 401 { return }
            throw Self.mapToDomain(error)
        }
    }

    private func issue(_ endpoint: Endpoint<AuthTokenPairDTO>) async throws {
        let tokens: AuthTokens
        do {
            tokens = try await client.request(endpoint).toTokens()
        } catch let error as NetworkError {
            throw Self.mapToDomain(error)
        }
        do {
            try store.save(tokens)
        } catch {
            throw DomainError.sessionUnavailable
        }
    }

    static func mapToDomain(_ error: NetworkError) -> Error {
        if case .cancelled = error { return CancellationError() }
        if error.isNetworkUnavailable { return DomainError.networkUnavailable }

        switch (error.statusCode, error.errorCode) {
        case (_, "INVALID_SOCIAL_TOKEN"): return DomainError.invalidSocialToken
        case (_, "PROVIDER_UNAVAILABLE"), (502, _): return DomainError.providerUnavailable
        case (_, "INVALID_REFRESH_TOKEN"), (_, "TOKEN_EXPIRED"): return DomainError.sessionExpired
        case (401, _): return error.unauthorizedReason
        default:
            error.logUntranslated()
            return DomainError.unknown
        }
    }
}
