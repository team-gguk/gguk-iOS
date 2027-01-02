import DesignSystem

public struct LoginSheetCopy: Equatable, Sendable {
    public let title: String
    public let message: String
    public let messageTypography: MHTypography
    public let dismissTitle: String?

    public init(
        title: String,
        message: String,
        messageTypography: MHTypography = .body1NormalMedium,
        dismissTitle: String? = "나중에 할게요"
    ) {
        self.title = title
        self.message = message
        self.messageTypography = messageTypography
        self.dismissTitle = dismissTitle
    }
}

public extension LoginSheetCopy {
    static let sharedRoomGate = LoginSheetCopy(
        title: "공동방을 만들려면\n로그인이 필요해요",
        message: "친구와 함께 쓰는 기능이라 계정이 필요해요.\n로그인 후 만들기를 이어갈 수 있어요."
    )

    /// 로그인 도입 전에 참여한 공동방을 비회원이 눌렀을 때. (문구 시안 없음 — 기획 확인 대상)
    static let existingSharedRoomGate = LoginSheetCopy(
        title: "공동방을 이용하려면\n로그인이 필요해요",
        message: "친구와 함께 쓰는 기능이라 계정이 필요해요.\n로그인 후 바로 이어갈 수 있어요."
    )

    static let inviteJoinGate = LoginSheetCopy(
        title: "공동방에 참여하려면\n로그인이 필요해요",
        message: "친구와 함께 쓰는 기능이라 계정이 필요해요.\n로그인 후 바로 참여할 수 있어요."
    )

    static let signInOrSignUp = LoginSheetCopy(
        title: "로그인 또는 회원가입",
        message: "처음이라면 바로 가입되고,\n이미 계정이 있다면 로그인돼요.",
        messageTypography: .body2NormalMedium
    )

    static let addLoginMethod = LoginSheetCopy(
        title: "로그인 방법 추가",
        message: "연결하면 이 방법으로도 같은 계정에\n로그인할 수 있어요.",
        dismissTitle: "취소"
    )
}
