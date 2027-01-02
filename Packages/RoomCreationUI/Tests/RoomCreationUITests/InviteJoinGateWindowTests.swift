import Testing
@testable import RoomCreationUI

@MainActor
struct InviteJoinGateWindowTests {
    @Test("로그인 시트를 띄울 창이 없으면 게이트를 닫아 다음 요청을 막지 않는다")
    func present_withoutScene_closesGate() {
        var state = InviteJoinGateState()
        state.isLoginSheetPresented = true
        let store = InviteJoinGateStore(state, reduce: inviteJoinGateReducer(gate: StubSignInGate().gate))
        InviteJoinGateWindowPresenter().present(store, purpose: .useExistingSharedRoom)
        #expect(store.state.isLoginSheetPresented == false)
    }
}
