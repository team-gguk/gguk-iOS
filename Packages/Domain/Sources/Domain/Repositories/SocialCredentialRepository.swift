import Foundation

public protocol SocialCredentialRepository: Sendable {
    func credential(for provider: SocialProvider) async throws -> SocialCredential
}
