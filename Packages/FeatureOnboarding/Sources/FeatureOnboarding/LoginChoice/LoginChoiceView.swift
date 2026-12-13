import DesignSystem
import Domain
import ProfileSetupUI
import RoomCreationUI
import SwiftUI

public struct LoginChoiceView: View {
    private let coordinator: OnboardingCoordinator
    @State private var store: LoginChoiceStore?

    public init(coordinator: OnboardingCoordinator) {
        self.coordinator = coordinator
    }

    public var body: some View {
        @Bindable var coordinator = coordinator
        NavigationStack(path: $coordinator.path) {
            content
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: OnboardingRoute.self) { route in
                    switch route {
                    case .profileSetup:
                        ProfileSetupScreen(
                            makeStore: coordinator.makeProfileSetupStore,
                            onBack: { [weak coordinator] in coordinator?.pop() }
                        )
                    case .createRoom:
                        RoomFormView(makeStore: coordinator.makeRoomFormStore, showsBack: false)
                    case .inviteFriends:
                        InviteFriendsView(makeStore: coordinator.makeInviteFriendsStore)
                    case .tutorial:
                        TutorialView(makeStore: coordinator.makeTutorialStore)
                    }
                }
        }
    }

    @ViewBuilder private var content: some View {
        if let store {
            LoginChoiceContentView(store: store)
        } else {
            ProgressView()
                .task { store = coordinator.makeLoginChoiceStore() }
        }
    }
}

struct LoginChoiceContentView: View {
    let store: LoginChoiceStore

    var body: some View {
        LoginChoiceLayout(
            providers: store.state.providers.map(\.socialLoginProvider),
            hasFailed: store.state.hasFailed,
            onSelect: { store.send(.tapSignIn(SocialProvider($0))) },
            onBrowse: { store.send(.tapBrowse) }
        )
        .task(id: store.state.hasFailed) {
            guard store.state.hasFailed else { return }
            do { try await Task.sleep(for: .seconds(3)) } catch { return }
            store.send(.dismissFailure)
        }
    }
}

struct LoginChoiceLayout: View {
    let providers: [MHSocialLoginProvider]
    let hasFailed: Bool
    let onSelect: (MHSocialLoginProvider) -> Void
    let onBrowse: () -> Void

    private enum Metric {
        static let logoTop: CGFloat = 76
        static let logoSize = CGSize(width: 116.75, height: 50)
        static let logoToCaption: CGFloat = 17.5
        static let captionWidth: CGFloat = 253
        static let captionToIllustration: CGFloat = 78.5
        static let illustrationSize = CGSize(width: 255, height: 195)
        static let choicesTop: CGFloat = 28
        static let horizontalPadding: CGFloat = 20
        static let buttonSpacing: CGFloat = 8
        static let buttonsToBrowse: CGFloat = 16
        static let choicesBottom: CGFloat = 24
        static let snackbarBottom: CGFloat = 16
    }

    var body: some View {
        VStack(spacing: 0) {
            Image("loginLogo", bundle: .module)
                .renderingMode(.template)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .foregroundStyle(.mhLabelNormal)
                .frame(width: Metric.logoSize.width, height: Metric.logoSize.height)
                .padding(.top, Metric.logoTop)
                .accessibilityLabel("gguk")
            Text("가고 싶던 곳이 다시 떠오르게, 꾹")
                .mhTypography(.body1NormalMedium)
                .foregroundStyle(.mhLabelAlternative)
                .multilineTextAlignment(.center)
                .frame(width: Metric.captionWidth)
                .padding(.top, Metric.logoToCaption)
            Image(MHHomeMascot.plain)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: Metric.illustrationSize.width, height: Metric.illustrationSize.height)
                .padding(.top, Metric.captionToIllustration)
                .accessibilityHidden(true)
            Spacer(minLength: 0)
            choices
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.mhBackgroundNormalAlternative)
        .overlay(alignment: .bottom) {
            if hasFailed {
                MHSnackbar(title: "로그인에 실패했어요. 다시 시도해주세요", icon: .circleExclamation)
                    .transition(.opacity)
                    .padding(.horizontal, Metric.horizontalPadding)
                    .padding(.bottom, Metric.snackbarBottom)
                    .accessibilityIdentifier("LoginChoice.error")
            }
        }
        .animation(.easeInOut(duration: 0.2), value: hasFailed)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("LoginChoice.screen")
    }

    private var choices: some View {
        VStack(spacing: Metric.buttonsToBrowse) {
            VStack(spacing: Metric.buttonSpacing) {
                ForEach(providers) { provider in
                    MHSocialLoginButton(provider) { onSelect(provider) }
                        .accessibilityIdentifier("LoginChoice.\(provider.rawValue)")
                }
            }
            MHTextButton("로그인 없이 둘러보기", variant: .assistive, size: .body2, action: onBrowse)
                .accessibilityIdentifier("LoginChoice.browse")
        }
        .padding(.top, Metric.choicesTop)
        .padding(.bottom, Metric.choicesBottom)
        .padding(.horizontal, Metric.horizontalPadding)
    }
}

extension SocialProvider {
    init(_ provider: MHSocialLoginProvider) {
        switch provider {
        case .kakao: self = .kakao
        case .apple: self = .apple
        case .google: self = .google
        }
    }

    var socialLoginProvider: MHSocialLoginProvider {
        switch self {
        case .kakao: .kakao
        case .apple: .apple
        case .google: .google
        }
    }
}

#Preview("Kakao · Apple") {
    LoginChoiceLayout(providers: [.kakao, .apple], hasFailed: false, onSelect: { _ in }, onBrowse: {})
}

#Preview("Kakao · Google") {
    LoginChoiceLayout(providers: [.kakao, .google], hasFailed: false, onSelect: { _ in }, onBrowse: {})
}
