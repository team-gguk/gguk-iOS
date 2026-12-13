import Foundation
import Networking

public actor AuthTokenRefresher: AuthTokenProvider {
    static let invalidRefreshTokenCode = "INVALID_REFRESH_TOKEN"

    private let store: AuthTokenStore
    private let client: HTTPClient
    private let now: @Sendable () -> Date
    private let leeway: TimeInterval
    private var inFlight: Task<String?, Never>?

    public init(
        store: AuthTokenStore,
        refreshClient: HTTPClient,
        leeway: TimeInterval = 60,
        now: @escaping @Sendable () -> Date = Date.init
    ) {
        self.store = store
        self.client = refreshClient
        self.leeway = leeway
        self.now = now
    }

    public func token() async -> String? {
        if inFlight == nil, let tokens = store.load(), tokens.isAccessValid(at: now(), leeway: leeway) {
            return tokens.accessToken
        }
        return await refresh()
    }

    public func refreshedToken() async -> String? {
        await refresh()
    }

    private func refresh() async -> String? {
        if let inFlight {
            return await inFlight.value
        }
        let task = Task { await self.performRefresh() }
        inFlight = task
        let result = await task.value
        inFlight = nil
        return result
    }

    private func performRefresh() async -> String? {
        guard let tokens = store.load() else { return nil }
        guard tokens.isRefreshValid(at: now()) else {
            store.clear()
            return nil
        }
        do {
            let renewed = try await client.request(AuthAPI.refresh(RefreshRequestDTO(refreshToken: tokens.refreshToken))).toTokens()
            try store.save(renewed)
            return renewed.accessToken
        } catch let error as NetworkError where error.statusCode == 401 {
            if error.errorCode == Self.invalidRefreshTokenCode {
                store.clear()
            }
            return nil
        } catch {
            return nil
        }
    }
}
