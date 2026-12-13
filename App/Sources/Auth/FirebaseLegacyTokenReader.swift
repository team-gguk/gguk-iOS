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
