import Domain
import FirebaseAuth
import Networking

struct FirebaseLegacyTokenReader: Sendable {
    init() {}

    var hasUser: Bool {
        Auth.auth().currentUser != nil
    }

    func currentIDToken(forcingRefresh: Bool = false) async -> String? {
        guard let user = Auth.auth().currentUser else { return nil }
        return try? await user.getIDTokenResult(forcingRefresh: forcingRefresh).token
    }

    func signInAnonymously() async throws {
        do {
            _ = try await Auth.auth().signInAnonymously()
        } catch {
            let isNetwork = (error as NSError).code == AuthErrorCode.networkError.rawValue
            throw isNetwork ? DomainError.networkUnavailable : DomainError.sessionUnavailable
        }
    }

    func signOut() throws {
        try Auth.auth().signOut()
    }
}

struct LegacyFallbackAuthTokenProvider: AuthTokenProvider {
    let primary: AuthTokenProvider
    let legacy: FirebaseLegacyTokenReader

    func token() async -> String? {
        if let token = await primary.token() { return token }
        return await legacy.currentIDToken()
    }

    func refreshedToken() async -> String? {
        if let token = await primary.refreshedToken() { return token }
        return await legacy.currentIDToken(forcingRefresh: true)
    }
}

struct LegacyMigratingAuthSessionRepository: AuthSessionRepository {
    let base: AuthSessionRepository
    let legacy: FirebaseLegacyTokenReader

    func hasSession() async -> Bool {
        if await base.hasSession() { return true }
        return legacy.hasUser
    }

    func restoreSession() async throws -> Bool {
        if try await base.restoreSession() {
            try? legacy.signOut()
            return true
        }
        return legacy.hasUser
    }

    func startGuest() async throws {
        do {
            try await base.startGuest()
            try? legacy.signOut()
        } catch DomainError.networkUnavailable {
            throw DomainError.networkUnavailable
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            if !legacy.hasUser {
                try await legacy.signInAnonymously()
            }
        }
    }

    func signIn(with credential: SocialCredential) async throws {
        try await base.signIn(with: credential)
        try? legacy.signOut()
    }

    func signOut() async throws {
        defer { try? legacy.signOut() }
        try await base.signOut()
    }
}
