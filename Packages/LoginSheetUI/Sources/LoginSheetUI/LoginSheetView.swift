import DesignSystem
import SwiftUI

public struct LoginSheetView: View {
    private let copy: LoginSheetCopy
    private let providers: [MHSocialLoginProvider]
    private let onSelect: (MHSocialLoginProvider) -> Void
    private let onDismiss: () -> Void

    public init(
        copy: LoginSheetCopy,
        providers: [MHSocialLoginProvider],
        onSelect: @escaping (MHSocialLoginProvider) -> Void,
        onDismiss: @escaping () -> Void = {}
    ) {
        self.copy = copy
        self.providers = providers
        self.onSelect = onSelect
        self.onDismiss = onDismiss
    }

    public var body: some View {
        VStack(spacing: 0) {
            grabber
            Spacer().frame(height: LoginSheetMetrics.grabberToTitle)
            Text(copy.title)
                .mhTypography(.title3Bold)
                .foregroundStyle(.mhLabelNormal)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            Spacer().frame(height: LoginSheetMetrics.titleToMessage)
            Text(copy.message)
                .mhTypography(copy.messageTypography)
                .foregroundStyle(.mhLabelAlternative)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            Spacer().frame(height: LoginSheetMetrics.messageToButtons)
            VStack(spacing: LoginSheetMetrics.buttonSpacing) {
                ForEach(providers) { provider in
                    MHSocialLoginButton(provider) { onSelect(provider) }
                }
            }
            if let dismissTitle = copy.dismissTitle {
                Spacer().frame(height: LoginSheetMetrics.buttonsToDismiss)
                MHTextButton(dismissTitle, variant: .assistive, size: .body2, action: onDismiss)
                    .accessibilityIdentifier("LoginSheet.dismiss")
            }
        }
        .padding(.top, LoginSheetMetrics.topPadding)
        .padding(.horizontal, LoginSheetMetrics.horizontalPadding)
        .frame(maxWidth: .infinity)
        .background(.mhBackgroundElevatedNormal)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("LoginSheet.sheet")
    }

    private var grabber: some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(.mhLineSolidNormal)
            .frame(width: LoginSheetMetrics.grabberWidth, height: LoginSheetMetrics.grabberHeight)
    }
}

enum LoginSheetMetrics {
    static let topPadding: CGFloat = 12
    static let horizontalPadding: CGFloat = 20
    static let grabberWidth: CGFloat = 38
    static let grabberHeight: CGFloat = 4
    static let grabberToTitle: CGFloat = 24
    static let titleToMessage: CGFloat = 8
    static let messageToButtons: CGFloat = 28
    static let buttonSpacing: CGFloat = 8
    static let buttonsToDismiss: CGFloat = 12
}

#Preview("공동방 생성 게이트 · Apple") {
    LoginSheetView(copy: .sharedRoomGate, providers: [.kakao, .apple], onSelect: { _ in })
}

#Preview("공동방 생성 게이트 · Google") {
    LoginSheetView(copy: .sharedRoomGate, providers: [.kakao, .google], onSelect: { _ in })
}

#Preview("로그인 또는 회원가입") {
    LoginSheetView(copy: .signInOrSignUp, providers: [.kakao, .apple], onSelect: { _ in })
}

#Preview("로그인 방법 추가") {
    LoginSheetView(copy: .addLoginMethod, providers: [.kakao, .google], onSelect: { _ in })
}

#Preview("시트로 띄우기") {
    Color.gray.sheet(isPresented: .constant(true)) {
        LoginSheetView(copy: .sharedRoomGate, providers: [.kakao, .apple], onSelect: { _ in })
            .presentationDetents([.height(342)])
            .presentationCornerRadius(20)
    }
}
