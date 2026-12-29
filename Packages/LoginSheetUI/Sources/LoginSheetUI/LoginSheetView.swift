import DesignSystem
import SwiftUI

public struct LoginSheetView: View {
    private let copy: LoginSheetCopy
    private let providers: [MHSocialLoginProvider]
    private let onSelect: (MHSocialLoginProvider) -> Void
    private let onDismiss: () -> Void
    /// 시트 높이. 문구마다 줄 수가 달라(제목 1~2줄, 닫기 버튼 유무) 고정값 대신 내용 높이를 재서 쓴다.
    @State private var contentHeight: CGFloat = LoginSheetMetrics.fallbackHeight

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
        // 첫 높이(fallbackHeight)보다 내용이 크면 글자가 한 줄로 눌리고, 그 눌린 높이를 재서 굳는다.
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        // 배경을 직접 칠하지 않는다. iOS 26+ 의 시트는 화면 가장자리에서 띄운 유리 판이라, 내용
        // 높이만큼만 색을 칠하면 유리 안에 흰 상자가 따로 떠 보인다(실기기 iOS 27 에서 확인).
        // 시트 표면은 시스템에 맡긴다 — iOS 17·18 은 불투명 시트 배경, iOS 26+ 는 유리.
        .frame(maxHeight: .infinity, alignment: .top)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("LoginSheet.sheet")
        // 띄우는 쪽마다 같은 값을 반복해 적던 시트 설정을 여기로 모았다.
        // `.height(_:)` 는 하단 안전영역 **위쪽** 높이라 내용 높이를 그대로 준다.
        .presentationDetents([.height(contentHeight)])
        .loginSheetCornerRadius()
    }

    private var grabber: some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(.mhLineSolidNormal)
            .frame(width: LoginSheetMetrics.grabberWidth, height: LoginSheetMetrics.grabberHeight)
    }
}

private extension View {
    /// 시안 radius 20 은 iOS 17·18 의 화면 폭 시트에만 준다. iOS 26+ 의 떠 있는 시트는 기기 모서리와
    /// 동심인 시스템 radius 를 쓰므로, 여기에 20 을 강제하면 모서리만 각져 보인다.
    @ViewBuilder
    func loginSheetCornerRadius() -> some View {
        if #available(iOS 26.0, *) {
            self
        } else {
            presentationCornerRadius(LoginSheetMetrics.legacyCornerRadius)
        }
    }
}

enum LoginSheetMetrics {
    /// 내용 높이를 재기 전 첫 프레임에 쓰는 높이(시안 342 − 하단 안전영역 34).
    static let fallbackHeight: CGFloat = 308
    static let legacyCornerRadius: CGFloat = 20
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
    }
}
