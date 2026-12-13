import DesignSystem
import Domain

extension SocialProvider {
    init(_ provider: MHSocialLoginProvider) {
        switch provider {
        case .kakao: self = .kakao
        case .apple: self = .apple
        case .google: self = .google
        }
    }
}

extension MHSocialLoginProvider {
    init(_ provider: SocialProvider) {
        switch provider {
        case .kakao: self = .kakao
        case .apple: self = .apple
        case .google: self = .google
        }
    }
}
