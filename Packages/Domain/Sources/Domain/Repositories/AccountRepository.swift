import Foundation

public protocol AccountRepository: Sendable {
    func link(_ credential: SocialCredential) async throws -> LinkedIdentity
    func unlink(_ provider: SocialProvider) async throws
    func withdraw() async throws
}
