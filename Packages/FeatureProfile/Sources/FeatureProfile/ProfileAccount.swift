import Domain

public struct ProfileAccount: Hashable, Sendable {
    public let linkedProviders: [SocialProvider]

    public init(linkedProviders: [SocialProvider]) {
        self.linkedProviders = linkedProviders
    }

    public init?(profile: Profile) {
        guard !profile.isGuest else { return nil }
        self.init(linkedProviders: profile.linkedProviders)
    }
}
