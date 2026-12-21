import DesignSystem
import Domain
import LoginSheetUI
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

private enum AccountDialog: Identifiable {
    case logout
    case unlink(SocialProvider)

    var id: String {
        switch self {
        case .logout: "logout"
        case .unlink(let provider): "unlink.\(provider.rawValue)"
        }
    }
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
                        ForEach(state.loginMethods, id: \.self) { provider in
                            methodRow(provider)
                        }
                    }
                    .padding(.top, Metric.titleToRowGap)

                    linkRow(
                        "로그인 방법 추가",
                        color: state.canAddLoginMethod ? .mhLabelNeutral : .mhLabelDisable,
                        identifier: "AccountInfo.addLoginMethod"
                    ) {
                        send(.tapAddLoginMethod)
                    }
                    .disabled(!state.canAddLoginMethod)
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
        .mhDialog(item: dialog) { dialog in
            makeDialog(dialog)
        }
        .sheet(isPresented: linkSheetBinding) {
            LoginSheetView(
                copy: .addLoginMethod,
                providers: state.linkableProviders.map(MHSocialLoginProvider.init),
                onSelect: { send(.selectLinkProvider(SocialProvider($0))) },
                onDismiss: { send(.dismissLinkSheet) }
            )
            .presentationDetents([.height(342)])
            .presentationCornerRadius(20)
        }
    }

    private func makeDialog(_ dialog: AccountDialog) -> MHDialog {
        switch dialog {
        case .logout:
            MHDialog(
                title: "로그아웃 하시겠어요?",
                message: "로그아웃해도 저장한 장소는\n계정에 안전하게 보관돼요.",
                cancel: MHAction("취소") { send(.dismissLogoutDialog) },
                confirm: MHAction("로그아웃") { send(.confirmLogout) }
            )
        case .unlink(let provider):
            MHDialog(
                title: "\(provider.methodName) 연결을 해제할까요?",
                message: unlinkMessage(provider),
                cancel: MHAction("취소") { send(.dismissUnlinkDialog) },
                confirm: MHAction("연결 해제") { send(.confirmUnlink) }
            )
        }
    }

    // Figma 6512:92200 — 「카카오로는 더 이상 로그인할 수 없어요.\n연결된 Google 계정으로 이용할 수 있어요.」
    // 남는 수단은 iOS 가 제공하는 수단(state.loginMethods) 중 해제 대상이 아닌 연결된 것이다.
    private func unlinkMessage(_ provider: SocialProvider) -> String {
        let first = "\(provider.methodName)\(provider.instrumentalParticle)는 더 이상 로그인할 수 없어요."
        guard let remaining = state.loginMethods.first(where: { $0 != provider && state.isLinked($0) }) else {
            return first
        }
        return first + "\n연결된 \(remaining.methodName) 계정으로 이용할 수 있어요."
    }

    private var dialog: AccountDialog? {
        if state.isLogoutDialogPresented { return .logout }
        if let provider = state.unlinkTarget { return .unlink(provider) }
        return nil
    }

    private var linkSheetBinding: Binding<Bool> {
        Binding(
            get: { state.isLinkSheetPresented },
            set: { if !$0 { send(.dismissLinkSheet) } }
        )
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .mhTypography(.headline1Bold)
            .foregroundStyle(Color.mhLabelNormal)
            .frame(height: Metric.titleHeight, alignment: .leading)
    }

    private func methodRow(_ provider: SocialProvider) -> some View {
        HStack(spacing: 8) {
            Text(provider.methodName)
                .mhTypography(.body1ReadingRegular)
                .foregroundStyle(Color.mhLabelNeutral)
            Spacer(minLength: 0)
            if state.isLinked(provider) {
                MHContentBadge("연결됨", variant: .outlined, color: .mhPrimaryNormal)
                    .accessibilityIdentifier("AccountInfo.method.\(provider.rawValue).linked")
                MHTextButton("해제", variant: .assistive, size: .body2) {
                    send(.tapUnlink(provider))
                }
                .disabled(!state.canUnlink(provider))
                .accessibilityIdentifier("AccountInfo.method.\(provider.rawValue).unlink")
            }
        }
        .frame(height: Metric.linkRowHeight)
        .accessibilityElement(children: .contain)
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

private extension SocialProvider {
    var methodName: String {
        switch self {
        case .kakao: "카카오"
        case .apple: "Apple"
        case .google: "Google"
        }
    }

    /// `methodName` 뒤에 붙는 조사 로/으로. 받침이 없거나 ㄹ 받침이면 "로", 그 외 받침은 "으로".
    /// 카카오(모음)·Apple(애플, ㄹ)·Google(구글, ㄹ) 모두 "로"다 — 영문 이름은 읽는 소리로 판정해 직접 적는다.
    var instrumentalParticle: String {
        switch self {
        case .kakao, .apple, .google: "로"
        }
    }
}

#Preview("계정 정보 · 다중 연결") {
    ProfileAccountInfoContentView(
        state: ProfileAccountInfoState(account: ProfileAccount(linkedProviders: [.kakao, .apple])),
        send: { _ in }
    )
}

#Preview("계정 정보") {
    ProfileAccountInfoContentView(
        state: ProfileAccountInfoState(account: ProfileAccount(linkedProviders: [.kakao])),
        send: { _ in }
    )
}
