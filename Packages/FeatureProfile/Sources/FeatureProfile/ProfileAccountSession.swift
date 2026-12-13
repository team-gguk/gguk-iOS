import DesignSystem

public struct ProfileAccount: Hashable, Sendable {
    public let linkedProviders: [MHSocialLoginProvider]

    public init(linkedProviders: [MHSocialLoginProvider]) {
        self.linkedProviders = linkedProviders
    }
}

public protocol ProfileAccountSession: Sendable {
    func currentAccount() -> ProfileAccount?
    func signIn(with provider: MHSocialLoginProvider) async throws -> ProfileAccount
    func signOut() async throws
    func withdraw() async throws
}
