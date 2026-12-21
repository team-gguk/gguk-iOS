import Foundation
import Testing
@testable import Domain

private let linkedAt = Date(timeIntervalSince1970: 0)

private func profile(_ providers: [SocialProvider]) -> Profile {
    Profile(
        id: "u1",
        nickname: "꾹이",
        avatarColor: .red,
        createdAt: nil,
        identities: providers.map { LinkedIdentity(provider: $0, linkedAt: linkedAt) }
    )
}

private final class FakeCredentials: SocialCredentialRepository, @unchecked Sendable {
    var error: DomainError?
    private(set) var requested: [SocialProvider] = []

    func credential(for provider: SocialProvider) async throws -> SocialCredential {
        requested.append(provider)
        if let error { throw error }
        switch provider {
        case .kakao: return .kakao(idToken: "k")
        case .google: return .google(idToken: "g")
        case .apple: return .apple(idToken: "a", authorizationCode: "c")
        }
    }
}

private final class FakeSession: AuthSessionRepository, @unchecked Sendable {
    var signInError: DomainError?
    private(set) var signedInWith: [SocialCredential] = []
    private(set) var signOutCount = 0

    var session = false
    private(set) var guestCount = 0

    var restorable = false

    func hasSession() async -> Bool { session }
    func restoreSession() async throws -> Bool { session || restorable }
    func startGuest() async throws { guestCount += 1; session = true }
    func signIn(with credential: SocialCredential) async throws {
        if let signInError { throw signInError }
        signedInWith.append(credential)
    }
    func signOut() async throws { signOutCount += 1 }
}

private final class FakeProfiles: ProfileRepository, @unchecked Sendable {
    var results: [Result<Profile, DomainError>]
    private(set) var meCount = 0

    init(_ results: [Result<Profile, DomainError>]) { self.results = results }

    func register(nickname: String, avatarColor: AvatarColor) async throws -> Profile { throw DomainError.unknown }
    func update(nickname: String?, avatarColor: AvatarColor?) async throws -> Profile { throw DomainError.unknown }
    func me() async throws -> Profile {
        defer { meCount += 1 }
        return try results[min(meCount, results.count - 1)].get()
    }
}

private final class FakeAccounts: AccountRepository, @unchecked Sendable {
    private(set) var linked: [SocialCredential] = []
    private(set) var unlinked: [SocialProvider] = []
    private(set) var withdrawCount = 0

    func link(_ credential: SocialCredential) async throws -> LinkedIdentity {
        linked.append(credential)
        return LinkedIdentity(provider: credential.provider, linkedAt: linkedAt)
    }
    func unlink(_ provider: SocialProvider) async throws { unlinked.append(provider) }
    func withdraw() async throws { withdrawCount += 1 }
}

private final class SpyCache: LastKnownProfileRepository, @unchecked Sendable {
    private(set) var saved: Profile?
    func lastKnownProfile() -> Profile? { saved }
    func save(_ profile: Profile) { saved = profile }
    func clear() { saved = nil }
}

@Suite struct ProfileIdentityTests {
    @Test func 연결된_수단이_없으면_게스트다() {
        #expect(profile([]).isGuest)
        #expect(!profile([.kakao]).isGuest)
    }

    @Test func 마지막_수단은_해제할_수_없다() {
        #expect(!profile([.kakao]).canUnlink(.kakao))
        #expect(profile([.kakao, .apple]).canUnlink(.apple))
        #expect(!profile([.kakao, .apple]).canUnlink(.google))
    }

    @Test func 연결된_제공자는_고정된_순서로_나온다() {
        #expect(profile([.google, .kakao]).linkedProviders == [.kakao, .google])
    }

    @Test func 애플_자격증명만_인가코드를_가진다() {
        #expect(SocialCredential.apple(idToken: "a", authorizationCode: "c").provider == .apple)
        #expect(SocialCredential.kakao(idToken: "k").provider == .kakao)
    }
}

@Suite struct SocialSignInUseCaseTests {
    @Test func 프로필이_있으면_기존회원이고_캐시에_남긴다() async throws {
        let session = FakeSession()
        let cache = SpyCache()
        let me = profile([.apple])
        let sut = DefaultSocialSignInUseCase(
            credentials: FakeCredentials(), session: session, profiles: FakeProfiles([.success(me)]), cache: cache
        )

        let outcome = try await sut.execute(provider: .apple)

        #expect(outcome == .existingMember(me))
        #expect(session.signedInWith == [.apple(idToken: "a", authorizationCode: "c")])
        #expect(cache.saved == me)
    }

    @Test func 미등록이면_신규회원이다() async throws {
        let sut = DefaultSocialSignInUseCase(
            credentials: FakeCredentials(), session: FakeSession(),
            profiles: FakeProfiles([.failure(.notRegistered)]), cache: SpyCache()
        )

        #expect(try await sut.execute(provider: .kakao) == .newMember)
    }

    @Test func 신규회원으로_로그인하면_직전_계정의_프로필을_버린다() async throws {
        let cache = SpyCache()
        cache.save(profile([.kakao]))
        let sut = DefaultSocialSignInUseCase(
            credentials: FakeCredentials(), session: FakeSession(),
            profiles: FakeProfiles([.failure(.notRegistered)]), cache: cache
        )

        _ = try await sut.execute(provider: .apple)

        #expect(cache.saved == nil)
    }

    @Test func 자격증명_취소는_서버를_부르지_않는다() async {
        let credentials = FakeCredentials()
        credentials.error = .signInCancelled
        let session = FakeSession()
        let sut = DefaultSocialSignInUseCase(
            credentials: credentials, session: session, profiles: FakeProfiles([.success(profile([]))]), cache: SpyCache()
        )

        await #expect(throws: DomainError.signInCancelled) { try await sut.execute(provider: .google) }
        #expect(session.signedInWith.isEmpty)
    }

    @Test func 소셜토큰_검증실패는_그대로_올라간다() async {
        let session = FakeSession()
        session.signInError = .invalidSocialToken
        let sut = DefaultSocialSignInUseCase(
            credentials: FakeCredentials(), session: session, profiles: FakeProfiles([.success(profile([]))]), cache: SpyCache()
        )

        await #expect(throws: DomainError.invalidSocialToken) { try await sut.execute(provider: .kakao) }
    }
}

@Suite struct AccountUseCaseTests {
    @Test func 연결하면_갱신된_프로필을_돌려준다() async throws {
        let accounts = FakeAccounts()
        let updated = profile([.kakao, .google])
        let sut = DefaultLinkIdentityUseCase(
            credentials: FakeCredentials(), accounts: accounts, profiles: FakeProfiles([.success(updated)]), cache: SpyCache()
        )

        #expect(try await sut.execute(provider: .google) == updated)
        #expect(accounts.linked == [.google(idToken: "g")])
    }

    @Test func 마지막_수단_해제는_서버를_부르기_전에_막는다() async {
        let accounts = FakeAccounts()
        let sut = DefaultUnlinkIdentityUseCase(
            accounts: accounts, profiles: FakeProfiles([.success(profile([.kakao]))]), cache: SpyCache()
        )

        await #expect(throws: DomainError.lastIdentity) { try await sut.execute(provider: .kakao) }
        #expect(accounts.unlinked.isEmpty)
    }

    @Test func 해제하면_다시_읽은_프로필을_캐시에_남긴다() async throws {
        let accounts = FakeAccounts()
        let cache = SpyCache()
        let after = profile([.kakao])
        let sut = DefaultUnlinkIdentityUseCase(
            accounts: accounts, profiles: FakeProfiles([.success(profile([.kakao, .apple])), .success(after)]), cache: cache
        )

        #expect(try await sut.execute(provider: .apple) == after)
        #expect(accounts.unlinked == [.apple])
        #expect(cache.saved == after)
    }

    @Test func 로그아웃과_탈퇴는_각_저장소에_위임한다() async throws {
        let session = FakeSession()
        let accounts = FakeAccounts()

        try await DefaultSignOutUseCase(session: session).execute()
        try await DefaultWithdrawUseCase(accounts: accounts, session: session).execute()

        #expect(session.signOutCount == 2)
        #expect(accounts.withdrawCount == 1)
    }

    @Test func 게스트_시작은_세션이_없을_때만_발급받는다() async throws {
        let session = FakeSession()

        try await DefaultStartGuestSessionUseCase(session: session).execute()
        try await DefaultStartGuestSessionUseCase(session: session).execute()

        #expect(session.guestCount == 1)
    }

    @Test func 복원할_세션이_없으면_거짓이고_게스트를_만들지_않는다() async throws {
        let session = FakeSession()

        #expect(try await DefaultRestoreSessionUseCase(session: session).execute() == false)
        #expect(session.guestCount == 0)
    }

    @Test func 이어쓸_세션이_있으면_참이다() async throws {
        let session = FakeSession()
        session.restorable = true

        #expect(try await DefaultRestoreSessionUseCase(session: session).execute())
    }
}
