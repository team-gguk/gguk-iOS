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
        let current = try await bearerToCarryOver()
        try await issue(AuthAPI.login(SocialCredentialRequestDTO(credential), bearer: current))
    }

    /// 지금 쓰던 계정(비회원)의 데이터를 로그인할 계정으로 넘기기 위해 login 에 실을 Bearer.
    ///
    /// 서버는 login 에 실린 Bearer 로만 이전 계정을 알아본다 — 빠지면 데이터를 옮기지 않고 새 로그인으로
    /// 처리하고, 이어서 `issue` 가 저장소의 이전 토큰을 덮어써 되찾을 길도 없어진다. 그래서
    /// - Firebase 세션만 있으면 먼저 꾹 게스트로 이관해 토큰을 얻는다(서버가 이관을 거절하면 넘길 것이 없다).
    /// - 세션은 있는데 토큰을 못 얻었고 저장소가 그대로면 일시 장애다 — 로그인을 멈추고 재시도하게 한다.
    /// - 저장소가 비었으면 갱신이 최종 실패한 것(`AuthTokenRefresher`)이라 넘길 세션이 없다.
    private func bearerToCarryOver() async throws -> String? {
        if store.load() == nil {
            guard try await restoreSession() else { return nil }
        }
        if let token = await tokenProvider.token() { return token }
        guard store.load() == nil else { throw DomainError.networkUnavailable }
        return nil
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
