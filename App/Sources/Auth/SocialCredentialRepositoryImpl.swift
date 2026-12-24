import Domain

final class SocialCredentialRepositoryImpl: SocialCredentialRepository {
    private let providers: [SocialProvider: any SocialCredentialProviding]

    init(providers: [SocialProvider: any SocialCredentialProviding]) {
        self.providers = providers
    }

    @MainActor
    convenience init() {
        self.init(providers: [.apple: AppleCredentialProvider(), .kakao: KakaoCredentialProvider()])
    }

    func credential(for provider: SocialProvider) async throws -> SocialCredential {
        guard let source = providers[provider] else {
            throw DomainError.providerUnavailable
        }
        return try await source.credential()
    }
}
