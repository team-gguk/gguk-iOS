import SwiftUI

public extension View {
    func inviteJoinGateSheet(_ store: InviteJoinGateStore?) -> some View {
        sheet(isPresented: Binding(
            get: { store?.state.isLoginSheetPresented ?? false },
            set: { if !$0 { store?.send(.dismissLoginSheet) } }
        )) {
            SignInGateSheetContent(
                copy: .inviteJoinGate,
                isSigningIn: store?.state.isSigningIn ?? false,
                isFailureVisible: store?.state.notice == .signInFailed,
                onSelect: { store?.send(.selectLoginProvider($0)) },
                onDismiss: { store?.send(.dismissLoginSheet) },
                onFailureExpired: { store?.send(.dismissNotice) }
            )
        }
    }
}
