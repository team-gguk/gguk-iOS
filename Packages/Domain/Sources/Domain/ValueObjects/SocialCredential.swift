import Foundation

public enum SocialCredential: Equatable, Sendable {
    case kakao(idToken: String)
    case google(idToken: String)
    case apple(idToken: String, authorizationCode: String)

    public var provider: SocialProvider {
        switch self {
        case .kakao: .kakao
        case .google: .google
        case .apple: .apple
        }
    }
}
