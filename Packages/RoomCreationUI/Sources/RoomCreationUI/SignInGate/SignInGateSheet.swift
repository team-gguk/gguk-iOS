import DesignSystem
import Domain
import LoginSheetUI
import SwiftUI

/// 게이트가 화면에 띄우는 안내.
public enum SignInGateNotice: Equatable, Sendable {
    /// 소셜 로그인이 실패했다 — **시트 위에** 띄우고 시트는 그대로 둔다(014-1a).
    case signInFailed
    /// 회원 여부를 확인하지 못했다 — 시트를 띄우지 않고 화면에 띄운다.
    case networkUnavailable
}

/// 게이트 안내 스낵바.
public struct SignInGateNoticeSnackbar: View {
    private let notice: SignInGateNotice

    public init(_ notice: SignInGateNotice) {
        self.notice = notice
    }

    public var body: some View {
        switch notice {
        case .signInFailed:
            MHSnackbar(title: "로그인하지 못했어요", description: "잠시 후 다시 시도해 주세요", icon: .circleExclamation)
                .accessibilityIdentifier("SignInGate.failureNotice")
        case .networkUnavailable:
            // 스플래시(`LaunchSplashView`)의 네트워크 오류 문구와 같다.
            MHSnackbar(title: "네트워크 연결을 확인해주세요", icon: .circleExclamation)
                .accessibilityIdentifier("SignInGate.networkNotice")
        }
    }
}

/// 로그인 게이트 시트의 내용 — `.sheet` 안에 넣는다.
///
/// 시트를 띄우는 자리(`.sheet(isPresented:)`·`.sheet(item:)`)는 화면마다 달라 여기서 고르지 않는다.
/// 로그인 실패 안내는 **시트 안에** 그린다 — 시트 바깥 오버레이는 시트에 가려 보이지 않는다.
public struct SignInGateSheetContent: View {
    private let copy: LoginSheetCopy
    private let isSigningIn: Bool
    private let isFailureVisible: Bool
    private let onSelect: (SocialProvider) -> Void
    private let onDismiss: () -> Void
    private let onFailureExpired: () -> Void

    public init(
        copy: LoginSheetCopy,
        isSigningIn: Bool,
        isFailureVisible: Bool,
        onSelect: @escaping (SocialProvider) -> Void,
        onDismiss: @escaping () -> Void,
        onFailureExpired: @escaping () -> Void
    ) {
        self.copy = copy
        self.isSigningIn = isSigningIn
        self.isFailureVisible = isFailureVisible
        self.onSelect = onSelect
        self.onDismiss = onDismiss
        self.onFailureExpired = onFailureExpired
    }

    public var body: some View {
        LoginSheetView(
            copy: copy,
            providers: [.kakao, .apple],
            onSelect: { onSelect(SocialProvider($0)) },
            onDismiss: onDismiss
        )
        // 로그인 진행 중에는 버튼·스와이프를 막아 중복 요청과 진행 중 닫힘을 막는다.
        .disabled(isSigningIn)
        .interactiveDismissDisabled(isSigningIn)
        .overlay(alignment: .top) {
            if isFailureVisible {
                SignInGateNoticeSnackbar(.signInFailed)
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .allowsHitTesting(false)
                    .transition(.opacity)
                    .task {
                        do { try await Task.sleep(for: .seconds(3)) } catch { return }
                        onFailureExpired()
                    }
            }
        }
        .animation(.easeInOut(duration: 0.2), value: isFailureVisible)
        .presentationDetents([.height(342)])
        .presentationCornerRadius(20)
    }
}
