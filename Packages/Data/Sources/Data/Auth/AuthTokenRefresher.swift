import Foundation
import Logging
import Networking

public actor AuthTokenRefresher: AuthTokenProvider {
    static let invalidRefreshTokenCode = "INVALID_REFRESH_TOKEN"

    private let store: AuthTokenStore
    private let client: HTTPClient
    private let now: @Sendable () -> Date
    private let leeway: TimeInterval
    private var inFlight: Task<String?, Never>?
    /// 서버가 이미 회전시켰는데 저장에 실패한 새 토큰 쌍. `basis` 는 그 갱신에 쓴 직전 쌍이다.
    ///
    /// 서버는 갱신 즉시 옛 리프레시 토큰을 폐기하고 재사용을 감지하면 세션을 끊는다. 그래서 저장
    /// (Keychain)이 실패해도 새 쌍을 버리면 안 된다 — 다음 갱신이 옛 토큰을 보내 세션이 죽는다.
    /// 메모리에 들고 있다가 다음 호출마다 다시 저장을 시도한다.
    ///
    /// 저장소가 `basis` 에서 바뀌었으면(로그아웃의 clear, 로그인의 save) 이 값은 지난 세션 것이라 버린다.
    private var unsaved: (tokens: AuthTokens, basis: AuthTokens)?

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
        if inFlight == nil, let tokens = currentTokens(), tokens.isAccessValid(at: now(), leeway: leeway) {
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

    /// 지금 유효한 토큰 쌍. 저장 못 한 쌍이 살아 있으면 그것을 우선하고, 저장을 다시 시도한다.
    private func currentTokens() -> AuthTokens? {
        let stored = store.load()
        guard let pending = unsaved else { return stored }
        guard stored == pending.basis else {
            // 그사이 누군가 저장소를 비우거나 새 세션을 저장했다 — 들고 있던 쌍은 지난 세션 것이다.
            unsaved = nil
            return stored
        }
        persist(pending.tokens, basis: pending.basis)
        return pending.tokens
    }

    /// 저장에 실패해도 던지지 않는다. 새 쌍은 메모리에 남겨 다음 호출이 다시 저장한다.
    private func persist(_ tokens: AuthTokens, basis: AuthTokens) {
        do {
            try store.save(tokens)
            unsaved = nil
        } catch {
            unsaved = (tokens, basis)
            Log.warning("갱신한 토큰을 저장하지 못해 메모리에 보관한다", metadata: [
                "reason": String(describing: type(of: error)),
            ])
        }
    }

    private func clearSession() {
        unsaved = nil
        store.clear()
    }

    private func performRefresh() async -> String? {
        guard let tokens = currentTokens() else { return nil }
        guard tokens.isRefreshValid(at: now()) else {
            clearSession()
            return nil
        }
        // 기준은 **저장소에 실제로 있는 쌍**이다. 메모리의 쌍으로 갱신해도 저장소는 여전히 그 이전 쌍이라,
        // basis 를 저장소 값으로 두어야 다음 호출이 "저장소가 안 바뀌었다" 고 판정한다.
        let basis = unsaved?.basis ?? tokens
        let renewed: AuthTokens
        do {
            renewed = try await client.request(AuthAPI.refresh(RefreshRequestDTO(refreshToken: tokens.refreshToken))).toTokens()
        } catch let error as NetworkError where error.statusCode == 401 {
            if error.errorCode == Self.invalidRefreshTokenCode {
                clearSession()
            }
            return nil
        } catch {
            return nil
        }
        // 서버는 이미 옛 토큰을 폐기했다. 저장 실패로 새 쌍을 버리면 세션이 죽으므로 저장과 분리한다.
        persist(renewed, basis: basis)
        return renewed.accessToken
    }
}
