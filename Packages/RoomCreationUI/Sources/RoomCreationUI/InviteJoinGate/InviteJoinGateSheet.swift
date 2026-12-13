import DesignSystem
import Domain
import LoginSheetUI
import SwiftUI

public extension View {
    func inviteJoinGateSheet(_ store: InviteJoinGateStore?) -> some View {
        sheet(isPresented: Binding(
            get: { store?.state.isLoginSheetPresented ?? false },
            set: { if !$0 { store?.send(.dismissLoginSheet) } }
        )) {
            LoginSheetView(
                copy: .inviteJoinGate,
                providers: [.kakao, .apple],
                onSelect: { store?.send(.selectLoginProvider(SocialProvider($0))) },
                onDismiss: { store?.send(.dismissLoginSheet) }
            )
            .presentationDetents([.height(342)])
            .presentationCornerRadius(20)
        }
    }
}
