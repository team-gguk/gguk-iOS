import LoginSheetUI
import SwiftUI

/// 앱 루트가 로그인 시트를 띄우는 이유. 시트 문구를 가른다.
public enum InviteJoinGatePurpose: Equatable, Sendable {
    /// 초대 링크로 공동방에 합류한다.
    case joinInvite
    /// 공유 익스텐션에서 예전 공동방을 골라 앱으로 넘어왔다.
    case useExistingSharedRoom

    var copy: LoginSheetCopy {
        switch self {
        case .joinInvite: .inviteJoinGate
        case .useExistingSharedRoom: .existingSharedRoomGate
        }
    }
}

public extension View {
    /// 앱 밖(초대 링크·공유 익스텐션)에서 들어온 로그인 요청을 띄운다. 앱 루트에 한 번만 붙인다.
    ///
    /// **별도 창에 띄운다.** 요청은 사용자가 무엇을 보고 있든 들어오는데, 루트에 붙인 `.sheet` 는
    /// 다른 시트가 떠 있으면 그것이 닫힐 때까지 나타나지 않는다. 창을 나누면 보던 시트를 그대로 둔 채
    /// 그 위에 뜨고, 로그인 시트를 닫으면 보던 화면으로 돌아온다.
    func inviteJoinGateSheet(_ store: InviteJoinGateStore?, purpose: InviteJoinGatePurpose) -> some View {
        modifier(InviteJoinGateWindowModifier(store: store, purpose: purpose))
    }
}
