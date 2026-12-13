import DesignSystem
import SwiftUI

struct ProfileAccountInfoScreen: View {
    let makeStore: () -> ProfileAccountInfoStore
    @State private var store: ProfileAccountInfoStore?

    var body: some View {
        if let store {
            ProfileAccountInfoContentView(state: store.state, send: store.send)
        } else {
            Color.mhBackgroundNormalNormal
                .task { store = makeStore() }
        }
    }
}

private struct LogoutDialog: Identifiable {
    let id = 0
}

struct ProfileAccountInfoContentView: View {
    let state: ProfileAccountInfoState
    let send: (ProfileAccountInfoAction) -> Void

    var body: some View {
        VStack(spacing: 0) {
            MHTopNavigation(title: "계정 정보", onBack: { send(.tapBack) })
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    sectionTitle("로그인 방법")
                    VStack(spacing: Metric.rowGap) {
                        ForEach(state.loginMethods) { provider in
                            methodRow(provider)
                        }
                    }
                    .padding(.top, Metric.titleToRowGap)

                    linkRow("로그인 방법 추가", color: .mhLabelNeutral, identifier: "AccountInfo.addLoginMethod") {
                        send(.tapAddLoginMethod)
                    }
                    .padding(.top, Metric.rowGap)

                    Color.mhLineNormalAlternative
                        .frame(height: Metric.dividerHeight)
                        .padding(.vertical, Metric.sectionGap)

                    VStack(spacing: Metric.rowGap) {
                        linkRow("로그아웃", color: .mhLabelNeutral, identifier: "AccountInfo.logout") {
                            send(.tapLogout)
                        }
                        linkRow("회원 탈퇴", color: .mhLabelAlternative, identifier: "AccountInfo.withdraw") {
                            send(.tapWithdraw)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Metric.hPadding)
                .padding(.top, Metric.sectionGap)
            }
        }
        .background(Color.mhBackgroundNormalNormal)
        .toolbar(.hidden, for: .navigationBar)
        .mhDialog(item: state.isLogoutDialogPresented ? LogoutDialog() : nil) { _ in
            MHDialog(
                title: "로그아웃 할까요?",
                message: "다시 로그인하면 기록을 이어서 볼 수 있어요.",
                cancel: MHAction("취소") { send(.dismissLogoutDialog) },
                confirm: MHAction("로그아웃") { send(.confirmLogout) }
            )
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .mhTypography(.headline1Bold)
            .foregroundStyle(Color.mhLabelNormal)
            .frame(height: Metric.titleHeight, alignment: .leading)
    }

    private func methodRow(_ provider: MHSocialLoginProvider) -> some View {
        HStack(spacing: 8) {
            Text(provider.methodName)
                .mhTypography(.body1ReadingRegular)
                .foregroundStyle(Color.mhLabelNeutral)
            Spacer(minLength: 0)
            if state.isLinked(provider) {
                MHContentBadge("연결됨", variant: .outlined, color: .mhPrimaryNormal)
            }
        }
        .frame(height: Metric.linkRowHeight)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("AccountInfo.method.\(provider.rawValue)")
    }

    private func linkRow(
        _ title: String,
        color: Color,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .mhTypography(.body1ReadingRegular)
                .foregroundStyle(color)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: Metric.linkRowHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }

    private enum Metric {
        static let hPadding: CGFloat = 20
        static let sectionGap: CGFloat = 32
        static let titleHeight: CGFloat = 26
        static let titleToRowGap: CGFloat = 16
        static let rowGap: CGFloat = 12
        static let linkRowHeight: CGFloat = 26
        static let dividerHeight: CGFloat = 2
    }
}

private extension MHSocialLoginProvider {
    var methodName: String {
        switch self {
        case .kakao: "카카오"
        case .apple: "Apple"
        case .google: "Google"
        }
    }
}

#Preview("계정 정보") {
    ProfileAccountInfoContentView(
        state: ProfileAccountInfoState(account: ProfileAccount(linkedProviders: [.kakao])),
        send: { _ in }
    )
}
