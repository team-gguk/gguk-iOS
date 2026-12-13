import SwiftUI

public enum MHSocialLoginProvider: String, CaseIterable, Identifiable, Sendable {
    case kakao
    case apple
    case google

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .kakao: "카카오 로그인"
        case .apple: "Apple로 로그인"
        case .google: "Google로 로그인"
        }
    }

    var logo: Image {
        switch self {
        case .kakao: Image(MHIcon.logoKakao)
        case .apple: Image(MHIcon.logoApple)
        case .google: Image(dsImage: "logoGoogle")
        }
    }

    var background: Color {
        switch self {
        case .kakao: Color(red: 254 / 255, green: 229 / 255, blue: 0)
        case .apple: .black
        case .google: .white
        }
    }

    var foreground: Color {
        switch self {
        case .kakao: Color.black.opacity(0.85)
        case .apple: .white
        case .google: Color(red: 31 / 255, green: 31 / 255, blue: 31 / 255)
        }
    }

    var logoTint: Color {
        self == .apple ? .white : .black
    }

    var border: Color? {
        switch self {
        case .google: Color(red: 116 / 255, green: 119 / 255, blue: 117 / 255)
        case .kakao, .apple: nil
        }
    }

    var pressedOverlay: Color {
        self == .apple ? .white : .black
    }
}

public struct MHSocialLoginButton: View {
    private let provider: MHSocialLoginProvider
    private let action: () -> Void

    public init(_ provider: MHSocialLoginProvider, action: @escaping () -> Void) {
        self.provider = provider
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: MHSocialLoginButtonMetric.gap) {
                provider.logo
                    .resizable()
                    .frame(width: MHSocialLoginButtonMetric.iconSize, height: MHSocialLoginButtonMetric.iconSize)
                    .foregroundStyle(provider.logoTint)
                Text(provider.title)
                    .mhTypography(.body1NormalBold)
                    .lineLimit(1)
            }
        }
        .buttonStyle(MHSocialLoginButtonStyle(provider: provider))
        .accessibilityIdentifier("MHSocialLoginButton.\(provider.rawValue)")
    }
}

enum MHSocialLoginButtonMetric {
    static let height: CGFloat = 52
    static let cornerRadius: CGFloat = 12
    static let gap: CGFloat = 8
    static let iconSize: CGFloat = 24
    static let pressedOpacity: Double = 0.12
}

struct MHSocialLoginButtonStyle: ButtonStyle {
    let provider: MHSocialLoginProvider

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: MHSocialLoginButtonMetric.cornerRadius)
        configuration.label
            .foregroundStyle(provider.foreground)
            .frame(maxWidth: .infinity)
            .frame(height: MHSocialLoginButtonMetric.height)
            .background(provider.background)
            .overlay {
                if configuration.isPressed {
                    provider.pressedOverlay.opacity(MHSocialLoginButtonMetric.pressedOpacity)
                }
            }
            .overlay {
                if let border = provider.border {
                    shape.strokeBorder(border, lineWidth: 1)
                }
            }
            .clipShape(shape)
            .contentShape(shape)
    }
}

#Preview("MHSocialLoginButton") {
    VStack(spacing: 8) {
        ForEach(MHSocialLoginProvider.allCases) { provider in
            MHSocialLoginButton(provider) {}
        }
    }
    .padding(20)
}
