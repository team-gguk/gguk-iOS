import Domain
import Foundation
import Networking
import Testing
@testable import Data

struct AuthTokenRefresherTests {
    @Test("만료 전 액세스 토큰은 갱신 없이 그대로 돌려준다")
    func token_returnsValidAccess() async {
        let store = InMemoryAuthTokenStore(tokens: .fixture(access: "a1", accessIn: 600))
        let client = AuthStubClient { _ in AuthTokenPairDTO.fixture(access: "a2") }
        let sut = AuthTokenRefresher(store: store, refreshClient: client, now: { .reference })

        #expect(await sut.token() == "a1")
        #expect(await client.count(of: "api/v1/auth/refresh") == 0)
    }

    @Test("60초 안에 만료될 토큰은 먼저 갱신하고 새 리프레시 토큰을 저장한다")
    func token_refreshesNearExpiry() async {
        let store = InMemoryAuthTokenStore(tokens: .fixture(access: "a1", refresh: "r1", accessIn: 30))
        let client = AuthStubClient { _ in AuthTokenPairDTO.fixture(access: "a2", refresh: "r2") }
        let sut = AuthTokenRefresher(store: store, refreshClient: client, now: { .reference })

        #expect(await sut.token() == "a2")
        #expect(store.load()?.refreshToken == "r2")
        #expect(await client.bodies(of: "api/v1/auth/refresh") == [#"{"refreshToken":"r1"}"#])
    }

    @Test("동시에 여러 호출이 와도 갱신 요청은 하나만 나간다")
    func token_coalescesConcurrentRefresh() async {
        let store = InMemoryAuthTokenStore(tokens: .fixture(access: "a1", accessIn: -10))
        let client = AuthStubClient(delay: .milliseconds(100)) { _ in AuthTokenPairDTO.fixture(access: "a2") }
        let sut = AuthTokenRefresher(store: store, refreshClient: client, now: { .reference })

        let results = await withTaskGroup(of: String?.self) { group in
            for _ in 0..<20 { group.addTask { await sut.token() } }
            for _ in 0..<5 { group.addTask { await sut.refreshedToken() } }
            var collected: [String?] = []
            for await value in group { collected.append(value) }
            return collected
        }

        #expect(results.allSatisfy { $0 == "a2" })
        #expect(await client.count(of: "api/v1/auth/refresh") == 1)
    }

    @Test("INVALID_REFRESH_TOKEN 이면 저장소를 비우고 nil")
    func refresh_invalidClearsStore() async {
        let store = InMemoryAuthTokenStore(tokens: .fixture(accessIn: -10))
        let client = AuthStubClient { _ in throw NetworkError.unauthorized(code: "INVALID_REFRESH_TOKEN", message: "") }
        let sut = AuthTokenRefresher(store: store, refreshClient: client, now: { .reference })

        #expect(await sut.token() == nil)
        #expect(store.load() == nil)
    }

    @Test("일시적 실패는 토큰을 지우지 않는다")
    func refresh_transientKeepsStore() async {
        let store = InMemoryAuthTokenStore(tokens: .fixture(accessIn: -10))
        let client = AuthStubClient { _ in throw NetworkError.server(statusCode: 503) }
        let sut = AuthTokenRefresher(store: store, refreshClient: client, now: { .reference })

        #expect(await sut.refreshedToken() == nil)
        #expect(store.load() != nil)
    }

    @Test("리프레시 토큰까지 만료됐으면 요청 없이 비운다")
    func refresh_expiredRefreshClears() async {
        let store = InMemoryAuthTokenStore(tokens: .fixture(accessIn: -100, refreshIn: -1))
        let client = AuthStubClient { _ in AuthTokenPairDTO.fixture() }
        let sut = AuthTokenRefresher(store: store, refreshClient: client, now: { .reference })

        #expect(await sut.token() == nil)
        #expect(store.load() == nil)
        #expect(await client.count(of: "api/v1/auth/refresh") == 0)
    }

    @Test("갱신한 토큰 저장이 실패해도 새 액세스 토큰을 돌려주고, 다음 갱신은 새 리프레시 토큰을 쓴다")
    func refresh_saveFailure_keepsRenewedPairInMemory() async {
        let store = FlakySaveTokenStore(tokens: .fixture(access: "a1", refresh: "r1", accessIn: -10))
        store.failSaves = true
        let client = AuthStubClient { _ in AuthTokenPairDTO.fixture(access: "a2", refresh: "r2") }
        let sut = AuthTokenRefresher(store: store, refreshClient: client, now: { .reference })

        #expect(await sut.token() == "a2")
        #expect(store.load()?.refreshToken == "r1")      // 저장은 실패했다
        #expect(await sut.token() == "a2")               // 메모리의 쌍이 유효하니 갱신하지 않는다
        _ = await sut.refreshedToken()
        #expect(await client.bodies(of: "api/v1/auth/refresh") == [
            #"{"refreshToken":"r1"}"#, #"{"refreshToken":"r2"}"#,
        ])
    }

    @Test("저장 못 한 토큰은 다음 호출에서 다시 저장한다")
    func refresh_saveFailure_retriesSaveOnNextCall() async {
        let store = FlakySaveTokenStore(tokens: .fixture(access: "a1", refresh: "r1", accessIn: -10))
        store.failSaves = true
        let client = AuthStubClient { _ in AuthTokenPairDTO.fixture(access: "a2", refresh: "r2") }
        let sut = AuthTokenRefresher(store: store, refreshClient: client, now: { .reference })

        _ = await sut.token()
        store.failSaves = false

        #expect(await sut.token() == "a2")
        #expect(store.load()?.refreshToken == "r2")
        #expect(await client.count(of: "api/v1/auth/refresh") == 1)
    }

    @Test("저장소가 밖에서 비워지면 메모리에 남긴 토큰도 버린다")
    func refresh_saveFailure_droppedWhenStoreCleared() async {
        let store = FlakySaveTokenStore(tokens: .fixture(access: "a1", refresh: "r1", accessIn: -10))
        store.failSaves = true
        let client = AuthStubClient { _ in AuthTokenPairDTO.fixture(access: "a2", refresh: "r2") }
        let sut = AuthTokenRefresher(store: store, refreshClient: client, now: { .reference })

        _ = await sut.token()
        store.clear()   // 로그아웃

        #expect(await sut.token() == nil)
    }

    @Test("저장 실패 중 INVALID_REFRESH_TOKEN 이면 메모리의 쌍까지 버린다")
    func refresh_saveFailure_thenInvalidClearsEverything() async {
        let store = FlakySaveTokenStore(tokens: .fixture(access: "a1", refresh: "r1", accessIn: -10))
        store.failSaves = true
        let first = AuthTokenPairDTO.fixture(access: "a2", refresh: "r2")
        let client = AuthStubClient { _ in first }
        let sut = AuthTokenRefresher(store: store, refreshClient: client, now: { .reference })
        _ = await sut.token()

        await client.setHandler { _ in throw NetworkError.unauthorized(code: "INVALID_REFRESH_TOKEN", message: "") }
        #expect(await sut.refreshedToken() == nil)
        #expect(store.load() == nil)
        #expect(await sut.token() == nil)
    }

    @Test("세션이 없으면 nil")
    func token_noSession() async {
        let sut = AuthTokenRefresher(store: InMemoryAuthTokenStore(), refreshClient: AuthStubClient { _ in AuthTokenPairDTO.fixture() })
        #expect(await sut.token() == nil)
    }
}

struct AuthSessionRepositoryImplTests {
    private func makeSUT(
        store: InMemoryAuthTokenStore,
        legacy: String? = nil,
        handler: @escaping @Sendable (String) async throws -> any Sendable
    ) -> (AuthSessionRepositoryImpl, AuthStubClient) {
        let client = AuthStubClient(handler: handler)
        let refresher = AuthTokenRefresher(store: store, refreshClient: client, now: { .reference })
        let sut = AuthSessionRepositoryImpl(
            client: client, store: store, tokenProvider: refresher,
            legacyToken: { legacy }, now: { .reference }
        )
        return (sut, client)
    }

    @Test("hasSession 은 리프레시 토큰 만료 여부로 판단한다")
    func hasSession_checksRefreshExpiry() async {
        #expect(await makeSUT(store: InMemoryAuthTokenStore(tokens: .fixture(accessIn: -10))) { _ in AuthTokenPairDTO.fixture() }.0.hasSession())
        #expect(await !makeSUT(store: InMemoryAuthTokenStore(tokens: .fixture(refreshIn: -1))) { _ in AuthTokenPairDTO.fixture() }.0.hasSession())
        #expect(await !makeSUT(store: InMemoryAuthTokenStore()) { _ in AuthTokenPairDTO.fixture() }.0.hasSession())
    }

    @Test("게스트 시작은 레거시 토큰을 Bearer 로 싣고 받은 토큰을 저장한다")
    func startGuest_sendsLegacyBearer() async throws {
        let store = InMemoryAuthTokenStore()
        let (sut, client) = makeSUT(store: store, legacy: "firebase-id") { _ in AuthTokenPairDTO.fixture(access: "g1") }

        try await sut.startGuest()

        #expect(await client.authorization(of: "api/v1/auth/guest") == ["Bearer firebase-id"])
        #expect(store.load()?.accessToken == "g1")
    }

    @Test("유효한 세션이 있으면 서버를 부르지 않고 복원한다")
    func restore_withSession() async throws {
        let (sut, client) = makeSUT(store: InMemoryAuthTokenStore(tokens: .fixture()), legacy: "firebase-id") { _ in AuthTokenPairDTO.fixture() }
        #expect(try await sut.restoreSession())
        #expect(await client.authorization(of: "api/v1/auth/guest").isEmpty)
    }

    @Test("세션도 레거시 토큰도 없으면 게스트를 만들지 않는다")
    func restore_withoutAnything() async throws {
        let (sut, client) = makeSUT(store: InMemoryAuthTokenStore()) { _ in AuthTokenPairDTO.fixture() }
        #expect(try await !sut.restoreSession())
        #expect(await client.authorization(of: "api/v1/auth/guest").isEmpty)
    }

    @Test("레거시 토큰만 있으면 게스트로 이관해 복원한다")
    func restore_migratesLegacy() async throws {
        let store = InMemoryAuthTokenStore()
        let (sut, client) = makeSUT(store: store, legacy: "firebase-id") { _ in AuthTokenPairDTO.fixture(access: "g1") }
        #expect(try await sut.restoreSession())
        #expect(await client.authorization(of: "api/v1/auth/guest") == ["Bearer firebase-id"])
        #expect(store.load()?.accessToken == "g1")
    }

    @Test("레거시 이관이 서버에서 거절되면 로그인 화면으로 보내도록 거짓을 돌려준다")
    func restore_legacyRejected() async throws {
        let store = InMemoryAuthTokenStore()
        let (sut, _) = makeSUT(store: store, legacy: "firebase-id") { _ in throw NetworkError.server(statusCode: 501) }
        #expect(try await !sut.restoreSession())
        #expect(store.load() == nil)
    }

    @Test("레거시 토큰이 없으면 Authorization 없이 보낸다")
    func startGuest_withoutLegacy() async throws {
        let (sut, client) = makeSUT(store: InMemoryAuthTokenStore()) { _ in AuthTokenPairDTO.fixture() }
        try await sut.startGuest()
        #expect(await client.authorization(of: "api/v1/auth/guest") == [nil])
    }

    @Test("로그인은 현재 게스트 액세스 토큰을 Bearer 로 싣는다")
    func signIn_sendsGuestBearer() async throws {
        let store = InMemoryAuthTokenStore(tokens: .fixture(access: "guest-access", accessIn: 600))
        let (sut, client) = makeSUT(store: store) { _ in AuthTokenPairDTO.fixture(access: "member") }

        try await sut.signIn(with: .apple(idToken: "id", authorizationCode: "code"))

        #expect(await client.authorization(of: "api/v1/auth/login") == ["Bearer guest-access"])
        #expect(await client.bodies(of: "api/v1/auth/login") == [#"{"authorizationCode":"code","idToken":"id","provider":"apple"}"#])
        #expect(store.load()?.accessToken == "member")
    }

    @Test("세션 없이 로그인하면 Bearer 없이 보내고 authorizationCode 를 빼낸다")
    func signIn_withoutSession() async throws {
        let (sut, client) = makeSUT(store: InMemoryAuthTokenStore()) { _ in AuthTokenPairDTO.fixture() }
        try await sut.signIn(with: .kakao(idToken: "k"))
        #expect(await client.authorization(of: "api/v1/auth/login") == [nil])
        #expect(await client.bodies(of: "api/v1/auth/login") == [#"{"idToken":"k","provider":"kakao"}"#])
    }

    @Test("비회원 토큰 갱신이 일시 장애로 실패하면 로그인을 보내지 않고 기존 세션을 지킨다")
    func signIn_refreshTransientFailure_abortsAndKeepsGuest() async {
        let store = InMemoryAuthTokenStore(tokens: .fixture(access: "guest-access", accessIn: -10))
        let (sut, client) = makeSUT(store: store) { path in
            if path.contains("refresh") { throw NetworkError.server(statusCode: 500) }
            return AuthTokenPairDTO.fixture(access: "member")
        }

        await #expect(throws: DomainError.networkUnavailable) {
            try await sut.signIn(with: .kakao(idToken: "k"))
        }
        #expect(await client.authorization(of: "api/v1/auth/login").isEmpty)
        #expect(store.load()?.accessToken == "guest-access")
    }

    @Test("갱신이 최종 실패해 세션이 끝났으면 넘길 것이 없어 Bearer 없이 로그인한다")
    func signIn_refreshInvalid_proceedsWithoutBearer() async throws {
        let store = InMemoryAuthTokenStore(tokens: .fixture(accessIn: -10))
        let (sut, client) = makeSUT(store: store) { path in
            if path.contains("refresh") { throw NetworkError.unauthorized(code: "INVALID_REFRESH_TOKEN", message: "") }
            return AuthTokenPairDTO.fixture(access: "member")
        }

        try await sut.signIn(with: .kakao(idToken: "k"))

        #expect(await client.authorization(of: "api/v1/auth/login") == [nil])
        #expect(store.load()?.accessToken == "member")
    }

    @Test("Firebase 세션만 있으면 게스트로 이관한 뒤 그 토큰을 Bearer 로 싣는다")
    func signIn_legacyOnly_migratesThenCarriesBearer() async throws {
        let store = InMemoryAuthTokenStore()
        let (sut, client) = makeSUT(store: store, legacy: "firebase-id") { path in
            path.contains("guest") ? AuthTokenPairDTO.fixture(access: "g1") : AuthTokenPairDTO.fixture(access: "member")
        }

        try await sut.signIn(with: .kakao(idToken: "k"))

        #expect(await client.authorization(of: "api/v1/auth/guest") == ["Bearer firebase-id"])
        #expect(await client.authorization(of: "api/v1/auth/login") == ["Bearer g1"])
        #expect(store.load()?.accessToken == "member")
    }

    @Test("Firebase 이관이 통신 장애로 실패하면 로그인을 보내지 않는다")
    func signIn_legacyMigrationOffline_aborts() async {
        let (sut, client) = makeSUT(store: InMemoryAuthTokenStore(), legacy: "firebase-id") { _ in
            throw NetworkError.transport(reason: .notConnected)
        }

        await #expect(throws: DomainError.networkUnavailable) {
            try await sut.signIn(with: .kakao(idToken: "k"))
        }
        #expect(await client.authorization(of: "api/v1/auth/login").isEmpty)
    }

    @Test("서버가 Firebase 이관을 거절하면 넘길 것이 없어 Bearer 없이 로그인한다")
    func signIn_legacyRejected_proceedsWithoutBearer() async throws {
        let (sut, client) = makeSUT(store: InMemoryAuthTokenStore(), legacy: "firebase-id") { path in
            if path.contains("guest") { throw NetworkError.unauthorized(code: "UNAUTHORIZED", message: "") }
            return AuthTokenPairDTO.fixture(access: "member")
        }

        try await sut.signIn(with: .kakao(idToken: "k"))

        #expect(await client.authorization(of: "api/v1/auth/login") == [nil])
    }

    @Test("서버 오류 코드를 도메인 오류로 번역한다", arguments: [
        (NetworkError.unauthorized(code: "INVALID_SOCIAL_TOKEN", message: ""), DomainError.invalidSocialToken),
        (NetworkError.client(statusCode: 502, code: "PROVIDER_UNAVAILABLE", message: ""), DomainError.providerUnavailable),
        (NetworkError.server(statusCode: 502), DomainError.providerUnavailable),
        (NetworkError.unauthorized(code: "TOKEN_EXPIRED", message: ""), DomainError.sessionExpired),
        (NetworkError.unauthorized(code: "INVALID_REFRESH_TOKEN", message: ""), DomainError.sessionExpired),
        (NetworkError.unauthorized(code: "UNAUTHORIZED", message: ""), DomainError.unauthorized),
        (NetworkError.transport(reason: .notConnected), DomainError.networkUnavailable),
        (NetworkError.badRequest(code: "VALIDATION_ERROR", message: ""), DomainError.unknown),
    ])
    func signIn_mapsErrors(error: NetworkError, expected: DomainError) async {
        let (sut, _) = makeSUT(store: InMemoryAuthTokenStore()) { _ in throw error }
        await #expect(throws: expected) {
            try await sut.signIn(with: .google(idToken: "g"))
        }
    }

    @Test("취소는 CancellationError 로 바뀐다")
    func signIn_cancelled() async {
        let (sut, _) = makeSUT(store: InMemoryAuthTokenStore()) { _ in throw NetworkError.cancelled }
        await #expect(throws: CancellationError.self) {
            try await sut.signIn(with: .google(idToken: "g"))
        }
    }

    @Test("로그아웃이 401 로 실패해도 토큰을 지운다")
    func signOut_clearsOn401() async throws {
        let store = InMemoryAuthTokenStore(tokens: .fixture(access: "a1", accessIn: 600))
        let (sut, client) = makeSUT(store: store) { _ in throw NetworkError.unauthorized(code: "UNAUTHORIZED", message: "") }

        try await sut.signOut()

        #expect(store.load() == nil)
        #expect(await client.authorization(of: "api/v1/auth/logout") == ["Bearer a1"])
    }

    @Test("로그아웃이 네트워크로 실패해도 토큰은 지우고 오류를 알린다")
    func signOut_clearsOnNetworkFailure() async {
        let store = InMemoryAuthTokenStore(tokens: .fixture(accessIn: 600))
        let (sut, _) = makeSUT(store: store) { _ in throw NetworkError.transport(reason: .notConnected) }

        await #expect(throws: DomainError.networkUnavailable) { try await sut.signOut() }
        #expect(store.load() == nil)
    }
}

struct AuthTokenPairDTOTests {
    @Test("ISO8601 만료 시각을 디코딩한다")
    func decodes() throws {
        let json = #"{"data":{"accessToken":"a","refreshToken":"r","accessExpiresAt":"2026-12-13T10:30:00.123Z","refreshExpiresAt":"2027-01-12T10:00:00Z"}}"#
        struct Wrapper: Decodable { let data: AuthTokenPairDTO }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let raw = try decoder.singleValueContainer().decode(String.self)
            if let date = try? Date(raw, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)) { return date }
            return try Date(raw, strategy: Date.ISO8601FormatStyle())
        }
        let tokens = try decoder.decode(Wrapper.self, from: Data(json.utf8)).data.toTokens()
        #expect(tokens.accessToken == "a")
        #expect(tokens.refreshExpiresAt > tokens.accessExpiresAt)
    }
}

private extension Date {
    static let reference = Date(timeIntervalSince1970: 1_800_000_000)
}

private extension AuthTokens {
    static func fixture(access: String = "access", refresh: String = "refresh", accessIn: TimeInterval = 1800, refreshIn: TimeInterval = 86_400) -> AuthTokens {
        AuthTokens(
            accessToken: access, refreshToken: refresh,
            accessExpiresAt: Date.reference.addingTimeInterval(accessIn),
            refreshExpiresAt: Date.reference.addingTimeInterval(refreshIn)
        )
    }
}

private extension AuthTokenPairDTO {
    static func fixture(access: String = "access", refresh: String = "refresh") -> AuthTokenPairDTO {
        AuthTokenPairDTO(
            accessToken: access, refreshToken: refresh,
            accessExpiresAt: Date.reference.addingTimeInterval(1800),
            refreshExpiresAt: Date.reference.addingTimeInterval(86_400)
        )
    }
}

/// `save` 를 실패시킬 수 있는 저장소. Keychain 쓰기 실패를 흉내 낸다.
private final class FlakySaveTokenStore: AuthTokenStore, @unchecked Sendable {
    struct SaveFailed: Error {}

    private let lock = NSLock()
    private var tokens: AuthTokens?
    private var _failSaves = false

    var failSaves: Bool {
        get { lock.withLock { _failSaves } }
        set { lock.withLock { _failSaves = newValue } }
    }

    init(tokens: AuthTokens?) {
        self.tokens = tokens
    }

    func load() -> AuthTokens? {
        lock.withLock { tokens }
    }

    func save(_ tokens: AuthTokens) throws {
        try lock.withLock {
            if _failSaves { throw SaveFailed() }
            self.tokens = tokens
        }
    }

    func clear() {
        lock.withLock { tokens = nil }
    }
}

private actor AuthStubClient: HTTPClient {
    struct Call {
        let path: String
        let authorization: String?
        let body: String?
    }

    private let delay: Duration?
    private var handler: @Sendable (String) async throws -> any Sendable
    private var calls: [Call] = []

    init(delay: Duration? = nil, handler: @escaping @Sendable (String) async throws -> any Sendable) {
        self.delay = delay
        self.handler = handler
    }

    func setHandler(_ handler: @escaping @Sendable (String) async throws -> any Sendable) {
        self.handler = handler
    }

    func request<T>(_ endpoint: Endpoint<T>) async throws -> T {
        var body: String?
        if case .json(let value) = endpoint.body {
            let encoder = JSONEncoder()
            encoder.outputFormatting = .sortedKeys
            body = (try? encoder.encode(value)).map { String(decoding: $0, as: UTF8.self) }
        }
        calls.append(Call(path: endpoint.path, authorization: endpoint.headers["Authorization"], body: body))
        if let delay { try await Task.sleep(for: delay) }
        let value = try await handler(endpoint.path)
        if T.self == OkResponse.self, let ok = try? JSONDecoder().decode(OkResponse.self, from: Data(#"{"ok":true}"#.utf8)) as? T {
            return ok
        }
        guard let typed = value as? T else { throw NetworkError.decodingFailed(description: "stub") }
        return typed
    }

    func requestPage<Element>(_ endpoint: PagedEndpoint<Element>) async throws -> Networking.Page<Element> {
        throw NetworkError.cancelled
    }

    func count(of path: String) -> Int {
        calls.filter { $0.path == path }.count
    }

    func authorization(of path: String) -> [String?] {
        calls.filter { $0.path == path }.map(\.authorization)
    }

    func bodies(of path: String) -> [String?] {
        calls.filter { $0.path == path }.map(\.body)
    }
}
