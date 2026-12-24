import Domain
import Foundation
import Networking
import Testing
@testable import Data

struct AccountRepositoryImplTests {
    @Test("연결은 자격증명을 POST /me/identities 로 보내고 연결 수단을 돌려준다")
    func link_postsCredential() async throws {
        let linkedAt = Date(timeIntervalSince1970: 100)
        let client = AccountStubClient(result: .success(LinkedIdentityDTO(provider: "kakao", linkedAt: linkedAt)))

        let identity = try await AccountRepositoryImpl(client: client).link(.kakao(idToken: "tok"))

        #expect(identity == LinkedIdentity(provider: .kakao, linkedAt: linkedAt))
        #expect(await client.lastPath == "api/v1/users/me/identities")
        #expect(await client.lastMethod == .post)
        #expect(await client.lastBody == SocialCredentialRequestDTO(.kakao(idToken: "tok")))
    }

    @Test("연결 해제는 DELETE /me/identities/{provider} 를 친다")
    func unlink_deletesProvider() async throws {
        let client = AccountStubClient(result: .success(try Self.ok()))

        try await AccountRepositoryImpl(client: client).unlink(.apple)

        #expect(await client.lastPath == "api/v1/users/me/identities/apple")
        #expect(await client.lastMethod == .delete)
    }

    @Test("탈퇴는 DELETE /me 를 친다")
    func withdraw_deletesMe() async throws {
        let client = AccountStubClient(result: .success(try Self.ok()))

        try await AccountRepositoryImpl(client: client).withdraw()

        #expect(await client.lastPath == "api/v1/users/me")
        #expect(await client.lastMethod == .delete)
    }

    @Test("errorCode 를 도메인 오류로 번역한다", arguments: [
        (NetworkError.conflict(code: "IDENTITY_ALREADY_LINKED", message: ""), DomainError.identityAlreadyLinked),
        (NetworkError.conflict(code: "PROVIDER_ALREADY_LINKED", message: ""), DomainError.providerAlreadyLinked),
        (NetworkError.conflict(code: "LAST_IDENTITY", message: ""), DomainError.lastIdentity),
        (NetworkError.unauthorized(code: "INVALID_SOCIAL_TOKEN", message: ""), DomainError.invalidSocialToken),
        (NetworkError.client(statusCode: 502, code: "PROVIDER_UNAVAILABLE", message: ""), DomainError.providerUnavailable),
        (NetworkError.server(statusCode: 502), DomainError.providerUnavailable),
        (NetworkError.unauthorized(code: "USER_NOT_REGISTERED", message: ""), DomainError.notRegistered),
        (NetworkError.unauthorized(code: "TOKEN_EXPIRED", message: ""), DomainError.unauthorized),
        (NetworkError.unauthorized(code: nil, message: nil), DomainError.unauthorized),
        (NetworkError.transport(reason: .notConnected), DomainError.networkUnavailable),
        (NetworkError.badRequest(code: "VALIDATION_ERROR", message: ""), DomainError.unknown),
        (NetworkError.forbidden(code: "GGUK_SESSION_REQUIRED", message: ""), DomainError.sessionExpired),
        (NetworkError.forbidden(code: "SOCIAL_LOGIN_REQUIRED", message: ""), DomainError.unknown),
        (NetworkError.notFound(code: "IDENTITY_NOT_FOUND", message: ""), DomainError.unknown),
        (NetworkError.server(statusCode: 500), DomainError.unknown),
    ])
    func mapsErrorCodes(network: NetworkError, expected: DomainError) async {
        let client = AccountStubClient(result: .failure(network))
        await #expect(throws: expected) {
            try await AccountRepositoryImpl(client: client).link(.google(idToken: "tok"))
        }
    }

    @Test("마지막 수단 해제 거절은 lastIdentity 로 온다")
    func unlink_lastIdentity() async {
        let client = AccountStubClient(result: .failure(NetworkError.conflict(code: "LAST_IDENTITY", message: "")))
        await #expect(throws: DomainError.lastIdentity) {
            try await AccountRepositoryImpl(client: client).unlink(.kakao)
        }
    }

    @Test("꾹 세션이 없으면 해제·탈퇴도 sessionExpired 로 온다")
    func unlinkAndWithdraw_sessionRequired() async {
        let client = AccountStubClient(result: .failure(NetworkError.forbidden(code: "GGUK_SESSION_REQUIRED", message: "")))
        await #expect(throws: DomainError.sessionExpired) {
            try await AccountRepositoryImpl(client: client).unlink(.kakao)
        }
        await #expect(throws: DomainError.sessionExpired) {
            try await AccountRepositoryImpl(client: client).withdraw()
        }
    }

    @Test("이미 끊긴 수단 해제(IDENTITY_NOT_FOUND)는 성공으로 본다")
    func unlink_identityNotFound_succeeds() async throws {
        let client = AccountStubClient(result: .failure(NetworkError.notFound(code: "IDENTITY_NOT_FOUND", message: "")))

        try await AccountRepositoryImpl(client: client).unlink(.apple)

        #expect(await client.lastPath == "api/v1/users/me/identities/apple")
    }

    @Test("해제 중 다른 404 는 여전히 unknown")
    func unlink_otherNotFound_isUnknown() async {
        let client = AccountStubClient(result: .failure(NetworkError.notFound(code: "NOT_FOUND", message: "")))
        await #expect(throws: DomainError.unknown) {
            try await AccountRepositoryImpl(client: client).unlink(.apple)
        }
    }

    @Test("탈퇴 중 제공자 장애는 providerUnavailable 로 온다")
    func withdraw_providerUnavailable() async {
        let client = AccountStubClient(result: .failure(NetworkError.server(statusCode: 502)))
        await #expect(throws: DomainError.providerUnavailable) {
            try await AccountRepositoryImpl(client: client).withdraw()
        }
    }

    @Test("취소는 CancellationError 로 되돌린다")
    func cancellation_isNotFailure() async {
        let client = AccountStubClient(result: .failure(NetworkError.cancelled))
        await #expect(throws: CancellationError.self) {
            try await AccountRepositoryImpl(client: client).withdraw()
        }
    }

    @Test("모르는 제공자로 연결 응답이 오면 unknown")
    func link_unknownProvider() async {
        let client = AccountStubClient(result: .success(LinkedIdentityDTO(provider: "naver", linkedAt: Date())))
        await #expect(throws: DomainError.unknown) {
            try await AccountRepositoryImpl(client: client).link(.kakao(idToken: "tok"))
        }
    }

    private static func ok() throws -> OkResponse {
        try APIDecoder.make().decode(OkResponse.self, from: Data(#"{"ok":true}"#.utf8))
    }
}

struct SocialCredentialRequestDTOTests {
    private func json(_ credential: SocialCredential) throws -> [String: String] {
        let data = try JSONEncoder().encode(SocialCredentialRequestDTO(credential))
        return try #require(JSONSerialization.jsonObject(with: data) as? [String: String])
    }

    @Test("apple 은 authorizationCode 를 싣는다")
    func apple_encodesAuthorizationCode() throws {
        #expect(try json(.apple(idToken: "id", authorizationCode: "code")) == [
            "provider": "apple", "idToken": "id", "authorizationCode": "code",
        ])
    }

    @Test("kakao·google 은 authorizationCode 키가 없다")
    func others_omitAuthorizationCode() throws {
        #expect(try json(.kakao(idToken: "k")) == ["provider": "kakao", "idToken": "k"])
        #expect(try json(.google(idToken: "g")) == ["provider": "google", "idToken": "g"])
    }
}

struct ProfileDTOIdentitiesTests {
    private func decode(_ json: String) throws -> Profile {
        try APIDecoder.make().decode(ProfileDTO.self, from: Data(json.utf8)).toDomain()
    }

    @Test("identities 를 Profile 로 옮긴다")
    func decodesIdentities() throws {
        let profile = try decode(#"""
        {"id":"u","nickname":"n","avatar":null,"createdAt":"2026-08-16T07:01:31.566Z",
         "identities":[{"provider":"apple","linkedAt":"2026-08-16T07:01:31Z"},{"provider":"kakao","linkedAt":"2026-08-17T07:01:31.000Z"}]}
        """#)
        #expect(profile.identities.map(\.provider) == [.apple, .kakao])
        #expect(profile.isGuest == false)
    }

    @Test("모르는 제공자는 버린다")
    func dropsUnknownProvider() throws {
        let profile = try decode(#"""
        {"id":"u","nickname":"n","createdAt":"2026-08-16T07:01:31Z",
         "identities":[{"provider":"naver","linkedAt":"2026-08-16T07:01:31Z"},{"provider":"google","linkedAt":"2026-08-16T07:01:31Z"}]}
        """#)
        #expect(profile.identities.map(\.provider) == [.google])
    }

    @Test("identities 가 없으면 빈 배열 — 게스트")
    func missingIdentitiesIsGuest() throws {
        let profile = try decode(#"{"id":"u","nickname":"n","createdAt":"2026-08-16T07:01:31Z"}"#)
        #expect(profile.identities.isEmpty)
        #expect(profile.isGuest)
    }
}

private actor AccountStubClient: HTTPClient {
    private let result: Result<any Sendable, Error>
    private(set) var lastPath: String?
    private(set) var lastMethod: HTTPMethod?
    private(set) var lastBody: SocialCredentialRequestDTO?

    init(result: Result<any Sendable, Error>) {
        self.result = result
    }

    func request<T>(_ endpoint: Endpoint<T>) async throws -> T {
        lastPath = endpoint.path
        lastMethod = endpoint.method
        if case .json(let body)? = endpoint.body {
            lastBody = body as? SocialCredentialRequestDTO
        }
        switch result {
        case .success(let value):
            guard let typed = value as? T else { throw NetworkError.cancelled }
            return typed
        case .failure(let error):
            throw error
        }
    }

    func requestPage<Element>(_ endpoint: PagedEndpoint<Element>) async throws -> Networking.Page<Element> {
        throw NetworkError.cancelled
    }
}
