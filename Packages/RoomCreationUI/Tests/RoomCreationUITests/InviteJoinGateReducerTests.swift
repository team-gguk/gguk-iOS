import MVITestSupport
import Testing
@testable import RoomCreationUI

@MainActor
struct InviteJoinGateReducerTests {
    private func makeStore(
        gate: StubSignInGate
    ) -> TestStore<InviteJoinGateState, InviteJoinGateAction, InviteJoinGateNav> {
        TestStore(InviteJoinGateState(), reduce: inviteJoinGateReducer(gate: gate.gate))
    }

    /// 비회원으로 시작해 시트가 뜬 상태까지 진행한다.
    private func guestStore(_ gate: StubSignInGate) async -> TestStore<InviteJoinGateState, InviteJoinGateAction, InviteJoinGateNav> {
        let store = makeStore(gate: gate)
        await store.send(.start)
        await store.receive(.signInChecked(.guest)) { $0.isLoginSheetPresented = true }
        return store
    }

    @Test("L1 — 로그인 상태면 시트 없이 합류로 진행한다")
    func signedIn_proceeds() async {
        let store = makeStore(gate: StubSignInGate(status: .signedIn))
        await store.send(.start)
        await store.receive(.signInChecked(.signedIn))
        store.receiveNavigation(.proceed)
        store.finish()
    }

    @Test("L1 — 회원 여부를 확인하지 못하면 시트를 띄우지 않고 unavailable 로 끝난다")
    func unavailable_doesNotShowSheet() async {
        let store = makeStore(gate: StubSignInGate(status: .unavailable))
        await store.send(.start)
        await store.receive(.signInChecked(.unavailable))
        store.receiveNavigation(.unavailable)
        store.finish()
    }

    @Test("L2 — 비회원이면 시트를 띄우고, 로그인 중에는 시트를 연 채 중복 탭을 막고, 성공하면 닫고 합류한다")
    func guest_signInSuccess_proceeds() async {
        let gate = StubSignInGate()
        let store = await guestStore(gate)
        await store.send(.selectLoginProvider(.kakao)) { $0.isSigningIn = true }
        await store.send(.selectLoginProvider(.apple))   // 진행 중 중복 탭 — 무시
        await store.send(.dismissLoginSheet)             // 진행 중 닫기 — 무시
        await store.receive(.signInFinished(.signedIn)) {
            $0.isSigningIn = false
            $0.isLoginSheetPresented = false
        }
        store.receiveNavigation(.proceed)
        #expect(gate.receivedProvider == .kakao)
        #expect(gate.signInCount == 1)
        store.finish()
    }

    @Test("L3 — 로그인이 실패하면 시트를 유지하고 실패 안내를 띄운다")
    func guest_signInFailure_keepsSheet() async {
        let store = await guestStore(StubSignInGate(result: .failed))
        await store.send(.selectLoginProvider(.apple)) { $0.isSigningIn = true }
        await store.receive(.signInFinished(.failed)) {
            $0.isSigningIn = false
            $0.notice = .signInFailed
        }
        await store.send(.dismissNotice) { $0.notice = nil }
        store.finish()
    }

    @Test("L3 — 소셜 로그인을 취소하면 안내 없이 시트에 머문다")
    func guest_signInCancelled_keepsSheet() async {
        let store = await guestStore(StubSignInGate(result: .cancelled))
        await store.send(.selectLoginProvider(.kakao)) { $0.isSigningIn = true }
        await store.receive(.signInFinished(.cancelled)) { $0.isSigningIn = false }
        store.finish()
    }

    @Test("L3 — 로그인 시트를 닫으면 합류하지 않고 취소로 끝난다")
    func guest_dismiss_cancels() async {
        let store = await guestStore(StubSignInGate())
        await store.send(.dismissLoginSheet) { $0.isLoginSheetPresented = false }
        store.receiveNavigation(.cancelled)
        await store.send(.dismissLoginSheet)
        store.finish()
    }
}
