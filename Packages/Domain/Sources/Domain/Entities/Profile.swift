import Foundation

public struct Profile: Equatable, Identifiable, Sendable {
    public let id: String
    public let nickname: String
    public let avatarColor: AvatarColor?
    public let createdAt: Date?
    public let identities: [LinkedIdentity]

    public init(
        id: String,
        nickname: String,
        avatarColor: AvatarColor?,
        createdAt: Date?,
        identities: [LinkedIdentity] = []
    ) {
        self.id = id
        self.nickname = nickname
        self.avatarColor = avatarColor
        self.createdAt = createdAt
        self.identities = identities
    }

    public var isGuest: Bool { identities.isEmpty }

    public var linkedProviders: [SocialProvider] {
        SocialProvider.allCases.filter { provider in identities.contains { $0.provider == provider } }
    }

    public func canUnlink(_ provider: SocialProvider) -> Bool {
        identities.count > 1 && identities.contains { $0.provider == provider }
    }
}
