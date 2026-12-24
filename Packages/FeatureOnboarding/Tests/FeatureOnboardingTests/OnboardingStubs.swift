import Core
import Domain
import Foundation
@testable import FeatureOnboarding

/// 온보딩 Coordinator 배선 테스트용 deps. 라우팅만 보는 테스트라 UseCase 는 실제로 부르지 않는다.
struct StubOnboardingDeps: OnboardingDeps {
    var signIn: SocialSignInUseCase = StubSignIn(outcome: .newMember)
    var startGuest: StartGuestSessionUseCase = StubStartGuest()
    var registerProfile: RegisterProfileUseCase = StubRegisterProfile()
    var createRoom: CreateRoomUseCase = StubCreateRoom()
    var fetchInviteCode: FetchInviteCodeUseCase = StubFetchInviteCode()
    var deeplink = DeeplinkConfiguration(scheme: "gguk", host: "gguk.org")
}

private struct StubRegisterProfile: RegisterProfileUseCase {
    func execute(nickname: String, avatarColor: AvatarColor) async throws -> Profile {
        Profile(id: "user-1", nickname: nickname, avatarColor: avatarColor, createdAt: nil)
    }
}

private struct StubCreateRoom: CreateRoomUseCase {
    func execute(name: String, description: String?, color: RoomColor) async throws -> Room {
        Room(
            id: "new", type: .shared, name: name, description: description, color: color,
            ownerId: "u1", createdAt: Date(timeIntervalSince1970: 0),
            pinCount: 0, memberCount: 1, users: []
        )
    }
}

private struct StubFetchInviteCode: FetchInviteCodeUseCase {
    func execute(roomId: String) async throws -> String { "K7Q2MZ" }
}

struct StubSignIn: SocialSignInUseCase {
    let outcome: SocialSignInOutcome
    func execute(provider: SocialProvider) async throws -> SocialSignInOutcome { outcome }
}

struct FailingSignIn: SocialSignInUseCase {
    struct Failure: Error {}
    func execute(provider: SocialProvider) async throws -> SocialSignInOutcome { throw Failure() }
}

struct CancelledSignIn: SocialSignInUseCase {
    func execute(provider: SocialProvider) async throws -> SocialSignInOutcome { throw CancellationError() }
}

struct DomainCancelledSignIn: SocialSignInUseCase {
    func execute(provider: SocialProvider) async throws -> SocialSignInOutcome { throw DomainError.signInCancelled }
}

struct DomainFailingSignIn: SocialSignInUseCase {
    let error: DomainError
    func execute(provider: SocialProvider) async throws -> SocialSignInOutcome { throw error }
}
