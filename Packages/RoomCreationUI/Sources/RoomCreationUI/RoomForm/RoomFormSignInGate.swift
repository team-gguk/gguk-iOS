import Domain

public enum RoomFormSignInResult: Equatable, Sendable {
    case signedIn
    case cancelled
    case failed
}

public struct RoomFormSignInGate: Sendable {
    private let fetchProfile: FetchProfileUseCase
    private let socialSignIn: SocialSignInUseCase

    public init(fetchProfile: FetchProfileUseCase, signIn: SocialSignInUseCase) {
        self.fetchProfile = fetchProfile
        self.socialSignIn = signIn
    }

    func isSignedIn() async -> Bool {
        guard let profile = try? await fetchProfile.execute() else { return false }
        return !profile.isGuest
    }

    func signIn(with provider: SocialProvider) async -> RoomFormSignInResult {
        do {
            _ = try await socialSignIn.execute(provider: provider)
            return .signedIn
        } catch is CancellationError {
            return .cancelled
        } catch DomainError.signInCancelled {
            return .cancelled
        } catch {
            return .failed
        }
    }
}
