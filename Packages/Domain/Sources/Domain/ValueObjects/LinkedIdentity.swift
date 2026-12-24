import Foundation

public struct LinkedIdentity: Equatable, Hashable, Sendable {
    public let provider: SocialProvider
    public let linkedAt: Date

    public init(provider: SocialProvider, linkedAt: Date) {
        self.provider = provider
        self.linkedAt = linkedAt
    }
}
