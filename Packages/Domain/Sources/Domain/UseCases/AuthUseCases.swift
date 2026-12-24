import Foundation

public enum SocialSignInOutcome: Equatable, Sendable {
    case newMember
    case existingMember(Profile)
}

public protocol SocialSignInUseCase: Sendable {
    func execute(provider: SocialProvider) async throws -> SocialSignInOutcome
}

public protocol SignOutUseCase: Sendable {
    func execute() async throws
}

public protocol WithdrawUseCase: Sendable {
    func execute() async throws
}

public protocol LinkIdentityUseCase: Sendable {
    func execute(provider: SocialProvider) async throws -> Profile
}

public protocol UnlinkIdentityUseCase: Sendable {
    func execute(provider: SocialProvider) async throws -> Profile
}

public struct DefaultSocialSignInUseCase: SocialSignInUseCase {
    private let credentials: SocialCredentialRepository
    private let session: AuthSessionRepository
    private let profiles: ProfileRepository
    private let cache: LastKnownProfileRepository

    public init(
        credentials: SocialCredentialRepository,
        session: AuthSessionRepository,
        profiles: ProfileRepository,
        cache: LastKnownProfileRepository
    ) {
        self.credentials = credentials
        self.session = session
        self.profiles = profiles
        self.cache = cache
    }

    public func execute(provider: SocialProvider) async throws -> SocialSignInOutcome {
        let credential = try await credentials.credential(for: provider)
        try await session.signIn(with: credential)
        do {
            let profile = try await profiles.me()
            cache.save(profile)
            return .existingMember(profile)
        } catch DomainError.notRegistered {
            // 새 계정에는 기억할 프로필이 없다. 직전 계정 것이 남아 있으면 그대로 비운다.
            cache.clear()
            return .newMember
        }
    }
}

public struct DefaultSignOutUseCase: SignOutUseCase {
    private let session: AuthSessionRepository

    public init(session: AuthSessionRepository) {
        self.session = session
    }

    public func execute() async throws {
        try await session.signOut()
    }
}

public struct DefaultWithdrawUseCase: WithdrawUseCase {
    private let accounts: AccountRepository
    private let session: AuthSessionRepository

    public init(accounts: AccountRepository, session: AuthSessionRepository) {
        self.accounts = accounts
        self.session = session
    }

    public func execute() async throws {
        try await accounts.withdraw()
        try? await session.signOut()
    }
}

public struct DefaultLinkIdentityUseCase: LinkIdentityUseCase {
    private let credentials: SocialCredentialRepository
    private let accounts: AccountRepository
    private let profiles: ProfileRepository
    private let cache: LastKnownProfileRepository

    public init(
        credentials: SocialCredentialRepository,
        accounts: AccountRepository,
        profiles: ProfileRepository,
        cache: LastKnownProfileRepository
    ) {
        self.credentials = credentials
        self.accounts = accounts
        self.profiles = profiles
        self.cache = cache
    }

    public func execute(provider: SocialProvider) async throws -> Profile {
        let credential = try await credentials.credential(for: provider)
        _ = try await accounts.link(credential)
        let profile = try await profiles.me()
        cache.save(profile)
        return profile
    }
}

public struct DefaultUnlinkIdentityUseCase: UnlinkIdentityUseCase {
    private let accounts: AccountRepository
    private let profiles: ProfileRepository
    private let cache: LastKnownProfileRepository

    public init(accounts: AccountRepository, profiles: ProfileRepository, cache: LastKnownProfileRepository) {
        self.accounts = accounts
        self.profiles = profiles
        self.cache = cache
    }

    public func execute(provider: SocialProvider) async throws -> Profile {
        let current = try await profiles.me()
        guard current.identities.count > 1 else { throw DomainError.lastIdentity }
        try await accounts.unlink(provider)
        let profile = try await profiles.me()
        cache.save(profile)
        return profile
    }
}
