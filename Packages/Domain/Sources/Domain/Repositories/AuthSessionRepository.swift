import Foundation

public protocol AuthSessionRepository: Sendable {
    func hasSession() async -> Bool
    func restoreSession() async throws -> Bool
    func startGuest() async throws
    func signIn(with credential: SocialCredential) async throws
    func signOut() async throws
}
