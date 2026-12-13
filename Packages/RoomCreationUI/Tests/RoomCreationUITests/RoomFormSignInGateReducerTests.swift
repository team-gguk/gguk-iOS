import DesignSystem
import Domain
import MVITestSupport
import Testing
@testable import RoomCreationUI

final class StubRoomFormSignInGate: RoomFormSignInGate, @unchecked Sendable {
    var signedIn: Bool
    var result: RoomFormSignInResult
    private(set) var receivedProvider: MHSocialLoginProvider?

    init(signedIn: Bool = false, result: RoomFormSignInResult = .signedIn) {
        self.signedIn = signedIn
        self.result = result
    }

    func isSignedIn() async -> Bool { signedIn }

    func signIn(with provider: MHSocialLoginProvider) async -> RoomFormSignInResult {
        receivedProvider = provider
        return result
    }
}

@MainActor
struct RoomFormSignInGateReducerTests {
    private func filledStore(
        gate: StubRoomFormSignInGate,
        create: StubCreateRoomUseCase = StubCreateRoomUseCase()
    ) async -> TestStore<RoomFormState, RoomFormAction, RoomFormNav> {
        let store = TestStore(RoomFormState(), reduce: roomFormReducer(.create(create: create, signInGate: gate)))
        await store.send(.roomNameChanged("민호야 잘하자")) { $0.roomName = "민호야 잘하자" }
        return store
    }

    @Test("L1 — 로그인 상태면 게이트 없이 저장 확인을 띄운다")
    func signedIn_showsSaveConfirm() async {
        let store = await filledStore(gate: StubRoomFormSignInGate(signedIn: true))
        await store.send(.tapSubmit)
        await store.receive(.signInChecked(isSignedIn: true)) { $0.dialog = .saveConfirm }
        store.finish()
    }

    @Test("L2 — 비로그인이면 로그인 시트를 띄우고, 성공하면 만들기 확인으로 이어져 생성된다")
    func signInSuccess_resumesCreation() async {
        let gate = StubRoomFormSignInGate()
        let create = StubCreateRoomUseCase()
        let store = await filledStore(gate: gate, create: create)

        await store.send(.tapSubmit)
        await store.receive(.signInChecked(isSignedIn: false)) { $0.isLoginSheetPresented = true }
        await store.send(.selectLoginProvider(.kakao)) { $0.isLoginSheetPresented = false }
        await store.receive(.signInFinished(.signedIn)) { $0.dialog = .saveConfirm }
        await store.send(.confirmSubmit) {
            $0.dialog = nil
            $0.isSaving = true
        }
        await store.receive(.saveSucceeded(roomId: "room-1")) { $0.isSaving = false }
        store.receiveNavigation(.didSubmit(roomId: "room-1"))

        #expect(gate.receivedProvider == .kakao)
        #expect(create.received?.name == "민호야 잘하자")
        store.finish()
    }

    @Test("L3 — 로그인 시트를 닫으면 안내만 띄우고 입력은 그대로, 생성하지 않는다")
    func cancel_keepsInput() async {
        let create = StubCreateRoomUseCase()
        let store = await filledStore(gate: StubRoomFormSignInGate(), create: create)

        await store.send(.tapSubmit)
        await store.receive(.signInChecked(isSignedIn: false)) { $0.isLoginSheetPresented = true }
        await store.send(.dismissLoginSheet) {
            $0.isLoginSheetPresented = false
            $0.isSignInNoticePresented = true
        }
        await store.send(.dismissLoginSheet)
        await store.send(.dismissSignInNotice) { $0.isSignInNoticePresented = false }

        #expect(store.currentState.roomName == "민호야 잘하자")
        #expect(create.received == nil)
        store.finish()
    }

    @Test("L3 — 인증 실패·취소면 안내를 띄우고 폼에 머문다")
    func failure_showsNotice() async {
        for result in [RoomFormSignInResult.failed, .cancelled] {
            let create = StubCreateRoomUseCase()
            let store = await filledStore(gate: StubRoomFormSignInGate(result: result), create: create)

            await store.send(.tapSubmit)
            await store.receive(.signInChecked(isSignedIn: false)) { $0.isLoginSheetPresented = true }
            await store.send(.selectLoginProvider(.apple)) { $0.isLoginSheetPresented = false }
            await store.receive(.signInFinished(result)) { $0.isSignInNoticePresented = true }

            #expect(store.currentState.roomName == "민호야 잘하자")
            #expect(create.received == nil)
            store.finish()
        }
    }

    @Test("L1 — 게이트 없는 진입(온보딩)은 기존대로 바로 저장 확인을 띄운다")
    func noGate_unchanged() async {
        let store = TestStore(RoomFormState(), reduce: roomFormReducer(.create(create: StubCreateRoomUseCase())))
        await store.send(.roomNameChanged("방")) { $0.roomName = "방" }
        await store.send(.tapSubmit) { $0.dialog = .saveConfirm }
        store.finish()
    }
}
