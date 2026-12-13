import DesignSystem

public enum RoomFormSignInResult: Equatable, Sendable {
    case signedIn
    case cancelled
    case failed
}

public protocol RoomFormSignInGate: Sendable {
    func isSignedIn() async -> Bool
    func signIn(with provider: MHSocialLoginProvider) async -> RoomFormSignInResult
}
