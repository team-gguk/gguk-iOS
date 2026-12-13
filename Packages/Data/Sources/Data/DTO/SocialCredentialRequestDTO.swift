import Domain

struct SocialCredentialRequestDTO: Encodable, Equatable, Sendable {
    let provider: String
    let idToken: String
    let authorizationCode: String?

    init(_ credential: SocialCredential) {
        provider = credential.provider.rawValue
        switch credential {
        case .kakao(let idToken), .google(let idToken):
            self.idToken = idToken
            authorizationCode = nil
        case .apple(let idToken, let authorizationCode):
            self.idToken = idToken
            self.authorizationCode = authorizationCode
        }
    }
}
