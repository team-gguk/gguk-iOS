import MVITestSupport
import Testing
@testable import RoomCreationUI

@MainActor
struct InviteJoinGateReducerTests {
    private func makeStore(
        gate: StubRoomFormSignInGate
    ) -> TestStore<InviteJoinGateState, InviteJoinGateAction, InviteJoinGateNav> {
        TestStore(InviteJoinGateState(), reduce: inviteJoinGateReducer(gate: gate.gate))
    }

    @Test("L1 — 로그인 상태면 시트 없이 합류로 진행한다")
    func signedIn_proceeds() async {
        let store = makeStore(gate: StubRoomFormSignInGate(signedIn: true))
        await store.send(.start)
        await store.receive(.signInChecked(isSignedIn: true))
        store.receiveNavigation(.proceed)
        store.finish()
    }

    @Test("L2 — 비회원이면 로그인 시트를 띄우고, 로그인에 성공하면 합류로 이어간다")
    func guest_signInSuccess_proceeds() async {
        let gate = StubRoomFormSignInGate()
        let store = makeStore(gate: gate)
        await store.send(.start)
        await store.receive(.signInChecked(isSignedIn: false)) { $0.isLoginSheetPresented = true }
        await store.send(.selectLoginProvider(.kakao)) {
            $0.isLoginSheetPresented = false
            $0.isSigningIn = true
        }
        await store.receive(.signInFinished(.signedIn)) { $0.isSigningIn = false }
        store.receiveNavigation(.proceed)
        #expect(gate.receivedProvider == .kakao)
        store.finish()
    }

    @Test("L3 — 로그인 시트를 닫으면 합류하지 않고 취소로 끝난다")
    func guest_dismiss_cancels() async {
        let store = makeStore(gate: StubRoomFormSignInGate())
        await store.send(.start)
        await store.receive(.signInChecked(isSignedIn: false)) { $0.isLoginSheetPresented = true }
        await store.send(.dismissLoginSheet) { $0.isLoginSheetPresented = false }
        store.receiveNavigation(.cancelled)
        await store.send(.dismissLoginSheet)
        store.finish()
    }

    @Test("L3 — 로그인이 실패하면 합류하지 않고 실패로 끝난다")
    func guest_signInFailure_fails() async {
        let store = makeStore(gate: StubRoomFormSignInGate(result: .failed))
        await store.send(.start)
        await store.receive(.signInChecked(isSignedIn: false)) { $0.isLoginSheetPresented = true }
        await store.send(.selectLoginProvider(.apple)) {
            $0.isLoginSheetPresented = false
            $0.isSigningIn = true
        }
        await store.receive(.signInFinished(.failed)) { $0.isSigningIn = false }
        store.receiveNavigation(.failed)
        store.finish()
    }

    @Test("L3 — 로그인 진행 중 사용자 취소는 취소로 끝난다")
    func guest_signInCancelled_cancels() async {
        let store = makeStore(gate: StubRoomFormSignInGate(result: .cancelled))
        await store.send(.start)
        await store.receive(.signInChecked(isSignedIn: false)) { $0.isLoginSheetPresented = true }
        await store.send(.selectLoginProvider(.kakao)) {
            $0.isLoginSheetPresented = false
            $0.isSigningIn = true
        }
        await store.receive(.signInFinished(.cancelled)) { $0.isSigningIn = false }
        store.receiveNavigation(.cancelled)
        store.finish()
    }
}
