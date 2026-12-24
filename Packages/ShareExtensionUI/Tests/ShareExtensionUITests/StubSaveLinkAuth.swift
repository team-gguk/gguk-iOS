import Domain
import Foundation

final class StubSaveLinkAuth: FetchProfileUseCase, SocialSignInUseCase, @unchecked Sendable {
    var signedIn: Bool
    var error: DomainError?
    private(set) var providers: [SocialProvider] = []

    init(signedIn: Bool = false, error: DomainError? = nil) {
        self.signedIn = signedIn
        self.error = error
    }

    func execute() async throws -> Profile {
        let identities = signedIn ? [LinkedIdentity(provider: .kakao, linkedAt: Date(timeIntervalSince1970: 0))] : []
        return Profile(id: "user-1", nickname: "민호", avatarColor: nil, createdAt: nil, identities: identities)
    }

    func execute(provider: SocialProvider) async throws -> SocialSignInOutcome {
        providers.append(provider)
        if let error { throw error }
        return .newMember
    }
}
