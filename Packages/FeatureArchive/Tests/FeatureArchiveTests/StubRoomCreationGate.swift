import Domain
import Foundation
import RoomCreationUI

/// 공동방 만들기 로그인 게이트 스텁 — 프로필 조회·소셜 로그인·로그인 시점을 한 객체가 흉내 낸다.
final class StubRoomCreationGate: FetchProfileUseCase, SocialSignInUseCase, RoomCreationSignInTimingUseCase, @unchecked Sendable {
    var status: SignInStatus
    var result: SignInResult
    var timing: RoomCreationSignInTiming
    private(set) var receivedProvider: SocialProvider?
    private(set) var signInCount = 0
    private(set) var timingCount = 0

    init(status: SignInStatus = .guest, result: SignInResult = .signedIn, timing: RoomCreationSignInTiming = .beforeForm) {
        self.status = status
        self.result = result
        self.timing = timing
    }

    var gate: RoomCreationGate {
        RoomCreationGate(signInGate: SignInGate(fetchProfile: self, signIn: self), timing: self)
    }

    func execute() async -> RoomCreationSignInTiming {
        timingCount += 1
        return timing
    }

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
        switch result {
        case .signedIn: return .newMember
        case .cancelled: throw DomainError.signInCancelled
        case .failed: throw DomainError.providerUnavailable
        }
    }
}
