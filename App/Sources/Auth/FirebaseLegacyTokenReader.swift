import Domain
import FirebaseAuth

struct FirebaseLegacyTokenReader: Sendable {
    init() {}

    func currentIDToken() async -> String? {
        guard let user = Auth.auth().currentUser else { return nil }
        return try? await user.getIDToken()
    }

    func signOut() throws {
        try Auth.auth().signOut()
    }
}

struct LegacyMigratingAuthSessionRepository: AuthSessionRepository {
    let base: AuthSessionRepository
    let legacy: FirebaseLegacyTokenReader

    func hasSession() async -> Bool {
        await base.hasSession()
    }

    func startGuest() async throws {
        try await base.startGuest()
        try? legacy.signOut()
    }

    func signIn(with credential: SocialCredential) async throws {
        try await base.signIn(with: credential)
    }

    func signOut() async throws {
        try await base.signOut()
    }
}
