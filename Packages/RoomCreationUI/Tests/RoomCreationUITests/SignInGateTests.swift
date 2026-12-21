import Domain
import Foundation
import Testing
@testable import RoomCreationUI

/// 게이트 테스트용 스텁 — 프로필 조회와 소셜 로그인을 한 객체가 흉내 낸다.
final class StubSignInGate: FetchProfileUseCase, SocialSignInUseCase, @unchecked Sendable {
    var status: SignInStatus
    var result: SignInResult
    var error: DomainError?
    private(set) var receivedProvider: SocialProvider?
    private(set) var signInCount = 0

    init(status: SignInStatus = .guest, result: SignInResult = .signedIn, error: DomainError? = nil) {
        self.status = status
        self.result = result
        self.error = error
    }

    var gate: SignInGate { SignInGate(fetchProfile: self, signIn: self) }

    func execute() async throws -> Profile {
        let identities: [LinkedIdentity]
        switch status {
        case .unavailable: throw DomainError.networkUnavailable
        case .signedIn: identities = [LinkedIdentity(provider: .kakao, linkedAt: Date(timeIntervalSince1970: 0))]
        case .guest: identities = []
        }
        return Profile(id: "user-1", nickname: "민호", avatarColor: nil, createdAt: nil, identities: identities)
    }

    func execute(provider: SocialProvider) async throws -> SocialSignInOutcome {
        receivedProvider = provider
        signInCount += 1
        if let error { throw error }
        switch result {
        case .signedIn: return .newMember
        case .cancelled: throw DomainError.signInCancelled
        case .failed: throw DomainError.providerUnavailable
        }
    }
}

struct SignInGateTests {
    @Test("L1 — 프로필이 회원이면 signedIn, 비회원이면 guest")
    func status_fromProfile() async throws {
        #expect(try await StubSignInGate(status: .signedIn).gate.status() == .signedIn)
        #expect(try await StubSignInGate(status: .guest).gate.status() == .guest)
    }

    @Test("L1 — 프로필을 읽지 못하면 비회원이 아니라 unavailable 이다")
    func status_fetchFailure_isUnavailable() async throws {
        struct Failing: FetchProfileUseCase {
            let error: DomainError
            func execute() async throws -> Profile { throw error }
        }
        for error in [DomainError.networkUnavailable, .profileFetchFailed, .unknown] {
            let gate = SignInGate(fetchProfile: Failing(error: error), signIn: StubSignInGate())
            #expect(try await gate.status() == .unavailable)
        }
    }

    @Test("L1 — 조회 취소는 결과로 바꾸지 않고 그대로 던진다")
    func status_cancellation_rethrows() async {
        struct Cancelled: FetchProfileUseCase {
            func execute() async throws -> Profile { throw CancellationError() }
        }
        let gate = SignInGate(fetchProfile: Cancelled(), signIn: StubSignInGate())
        await #expect(throws: CancellationError.self) { try await gate.status() }
    }

    @Test("L3 — 도메인 오류는 사용자 취소만 취소로, 나머지는 실패로 옮긴다")
    func domainErrors_mapToResult() async {
        let cases: [(DomainError, SignInResult)] = [
            (.signInCancelled, .cancelled),
            (.providerUnavailable, .failed),
            (.invalidSocialToken, .failed),
            (.sessionExpired, .failed),
        ]
        for (error, expected) in cases {
            let gate = StubSignInGate(error: error)
            #expect(await gate.gate.signIn(with: .kakao) == expected)
        }
    }
}
