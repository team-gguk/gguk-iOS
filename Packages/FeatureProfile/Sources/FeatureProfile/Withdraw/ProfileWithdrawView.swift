import DesignSystem
import SwiftUI

struct ProfileWithdrawScreen: View {
    let makeStore: () -> ProfileWithdrawStore
    @State private var store: ProfileWithdrawStore?

    var body: some View {
        if let store {
            ProfileWithdrawContentView(state: store.state, send: store.send)
        } else {
            Color.mhBackgroundNormalNormal
                .task { store = makeStore() }
        }
    }
}

private struct WithdrawConfirmDialog: Identifiable {
    let id = 0
}

struct ProfileWithdrawContentView: View {
    let state: ProfileWithdrawState
    let send: (ProfileWithdrawAction) -> Void

    // 서버 `DELETE /api/v1/users/me` 동작과 위키 「회원 탈퇴 시 방장을 자동 위임하고
    // 함께 쓰던 방의 장소와 코멘트는 남긴다」(2026-12-14)를 따른다.
    private let notices = [
        "개인방과 혼자 남은 공동방은 저장한 장소와 함께 삭제되며, 다시 복구할 수 없어요.",
        "함께 쓰던 공동방에 남긴 장소와 코멘트는 그대로 남고, '탈퇴한 사용자'로 표시돼요.",
        "방장인 공동방은 두 번째로 들어온 멤버에게 자동으로 넘어가요. 직접 고르려면 탈퇴 전에 그 방에서 먼저 넘겨 주세요.",
        "연결된 소셜 로그인이 모두 해제돼요. 소셜 계정 자체는 삭제되지 않아요.",
        "같은 소셜 계정으로 다시 가입하면 새 회원으로 시작해요."
    ]

    var body: some View {
        VStack(spacing: 0) {
            MHTopNavigation(title: "회원 탈퇴", onBack: { send(.tapBack) })
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("탈퇴하기 전에\n꼭 확인해 주세요")
                        .mhTypography(.title3Bold)
                        .foregroundStyle(Color.mhLabelNormal)
                        .accessibilityIdentifier("Withdraw.title")

                    VStack(alignment: .leading, spacing: Metric.noticeGap) {
                        ForEach(notices.indices, id: \.self) { index in
                            noticeRow(notices[index])
                        }
                    }
                    .padding(.top, Metric.titleToNoticeGap)

                    Color.mhLineNormalAlternative
                        .frame(height: Metric.dividerHeight)
                        .padding(.vertical, Metric.sectionGap)

                    agreementRow
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Metric.hPadding)
                .padding(.top, Metric.sectionGap)
            }
        }
        .safeAreaInset(edge: .bottom) {
            MHActionArea(
                main: MHAction("탈퇴하기", isEnabled: state.isWithdrawEnabled) { send(.tapWithdraw) },
                sticky: true,
                safeArea: false
            )
            .accessibilityIdentifier("Withdraw.submit")
        }
        .background(Color.mhBackgroundNormalNormal)
        .toolbar(.hidden, for: .navigationBar)
        .mhDialog(item: state.isConfirmDialogPresented ? WithdrawConfirmDialog() : nil) { _ in
            MHDialog(
                title: "정말 탈퇴하시겠어요?",
                message: "탈퇴하면 기록을 다시 복구할 수 없어요.",
                cancel: MHAction("취소") { send(.dismissConfirmDialog) },
                confirm: MHAction("탈퇴하기") { send(.confirmWithdraw) }
            )
        }
    }

    private func noticeRow(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Metric.dotToTextGap) {
            Circle()
                .fill(Color.mhStatusNegative)
                .frame(width: Metric.dotSize, height: Metric.dotSize)
                .alignmentGuide(.firstTextBaseline) { $0[.bottom] }
            Text(text)
                .mhTypography(.body1ReadingRegular)
                .foregroundStyle(Color.mhLabelNeutral)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private var agreementRow: some View {
        Button { send(.toggleAgreement) } label: {
            HStack(spacing: Metric.checkToTextGap) {
                MHCheckbox(state: state.isAgreed ? .checked : .unchecked)
                Text("위 내용을 모두 확인했어요")
                    .mhTypography(.body1NormalMedium)
                    .foregroundStyle(Color.mhLabelNormal)
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("Withdraw.agreement")
        .accessibilityAddTraits(state.isAgreed ? .isSelected : [])
    }

    private enum Metric {
        static let hPadding: CGFloat = 20
        static let sectionGap: CGFloat = 32
        static let titleToNoticeGap: CGFloat = 24
        static let noticeGap: CGFloat = 16
        static let dotSize: CGFloat = 6
        static let dotToTextGap: CGFloat = 10
        static let checkToTextGap: CGFloat = 8
        static let dividerHeight: CGFloat = 2
    }
}

#Preview("회원 탈퇴") {
    ProfileWithdrawContentView(state: ProfileWithdrawState(), send: { _ in })
}
