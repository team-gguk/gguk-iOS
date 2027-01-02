import Domain
import MVITestSupport
import Testing
@testable import RoomCreationUI

/// 게이트가 로그인 시점을 언제 묻는지 고정한다 — 실험 대상(비회원)이 아닌 사람이 섞이면 결과가 흐려진다.
struct RoomCreationGateTests {
    @Test("L1 — 비회원은 시점에 따라 갈리고, 시점은 비회원일 때만 묻는다")
    func entry() async throws {
        let cases: [(SignInStatus, RoomCreationSignInTiming, RoomCreationEntry, Int)] = [
            (.guest, .beforeForm, .requestSignIn, 1),
            (.guest, .onSubmit, .openForm(signIn: .required), 1),
            (.signedIn, .onSubmit, .openForm(signIn: .notNeeded), 0),
            (.unavailable, .onSubmit, .unavailable, 0),
        ]
        for (status, timing, expected, timingCount) in cases {
            let stub = StubRoomCreationGate(status: status, timing: timing)
            #expect(try await stub.gate.entry() == expected)
            #expect(stub.timingCount == timingCount)
        }
    }

    @Test("L1 — 실험 도구가 붙기 전에는 모두 A안이다")
    func defaultTiming_isBeforeForm() async {
        #expect(await DefaultRoomCreationSignInTimingUseCase().execute() == .beforeForm)
    }
}

/// B안 — 입력을 마친 비회원에게 생성 직전에 로그인을 요청한다.
@MainActor
struct RoomFormSignInTests {
    private typealias FormStore = TestStore<RoomFormState, RoomFormAction, RoomFormNav>

    /// 생성 버튼을 눌러 로그인 시트가 뜬 상태.
    private func sheetStore(_ create: StubCreateRoomUseCase, _ stub: StubRoomCreationGate) async -> FormStore {
        let store = FormStore(
            RoomFormState(roomName: "야호", signIn: .required),
            reduce: roomFormReducer(.create(create: create, signIn: .required, gate: stub.gate))
        )
        await store.send(.tapSubmit) { $0.gate.isLoginSheetPresented = true }   // 저장 확인보다 먼저다
        return store
    }

    private func signIn(_ store: FormStore) async {
        await store.send(.gate(.selectLoginProvider(.kakao))) {
            $0.gate.isSigningIn = true
        }
        await store.send(.gate(.selectLoginProvider(.apple)))   // 진행 중 중복 탭 — 안내할 계정도 바뀌지 않는다
        await store.receive(.gate(.signInFinished(.kakao, .signedIn))) {
            $0.gate.isSigningIn = false
            $0.gate.isLoginSheetPresented = false
            $0.requiresSignIn = false
            $0.signInNotice = RoomFormSignInNotice(provider: .kakao, resumesSubmit: true)
        }
    }

    @Test("L2 — 로그인하면 완료 안내 뒤 저장 확인이 이어지고, 확인해야 저장한다")
    func signIn_thenConfirms_thenSaves() async {
        let create = StubCreateRoomUseCase()
        let store = await sheetStore(create, StubRoomCreationGate(result: .signedIn))
        await signIn(store)
        await store.send(.signInNoticeExpired) {
            $0.signInNotice = nil
            $0.dialog = .saveConfirm
        }
        #expect(create.received == nil)
        await store.send(.confirmSubmit) {
            $0.dialog = nil
            $0.isSaving = true
        }
        await store.receive(.saveSucceeded(roomId: "room-1")) { $0.isSaving = false }
        store.receiveNavigation(.didSubmit(roomId: "room-1"))
        #expect(create.received?.name == "야호")
        store.finish()
    }

    @Test("L3 — 로그인을 취소하거나 실패하면 저장 확인으로 넘어가지 않고, 닫아도 입력이 남는다")
    func signInNotCompleted_keepsInput() async {
        let create = StubCreateRoomUseCase()
        let stub = StubRoomCreationGate(result: .cancelled)
        let store = await sheetStore(create, stub)
        await store.send(.gate(.selectLoginProvider(.kakao))) {
            $0.gate.isSigningIn = true
        }
        await store.receive(.gate(.signInFinished(.kakao, .cancelled))) { $0.gate.isSigningIn = false }

        stub.result = .failed
        await store.send(.gate(.selectLoginProvider(.apple))) {
            $0.gate.isSigningIn = true
        }
        await store.receive(.gate(.signInFinished(.apple, .failed))) {
            $0.gate.isSigningIn = false
            $0.gate.notice = .signInFailed
        }
        await store.send(.gate(.dismissLoginSheet)) {
            $0.gate.isLoginSheetPresented = false
            $0.gate.notice = nil
        }
        #expect(create.received == nil)
        #expect(store.currentState.roomName == "야호")
        await store.send(.tapSubmit) { $0.gate.isLoginSheetPresented = true }   // 다시 생성하면 또 묻는다
        store.finish()
    }

    @Test("L3 — 로그인 뒤에는 저장 확인을 취소하고 다시 눌러도 로그인을 또 요청하지 않는다")
    func afterSignIn_submitsWithoutSignIn() async {
        let store = await sheetStore(StubCreateRoomUseCase(), StubRoomCreationGate(result: .signedIn))
        await signIn(store)
        await store.send(.tapSubmit) {   // 안내가 떠 있을 때 눌러도 바로 확인으로 간다
            $0.signInNotice = nil
            $0.dialog = .saveConfirm
        }
        await store.send(.signInNoticeExpired)   // 늦게 온 만료 — 무시
        await store.send(.dismissDialog) { $0.dialog = nil }
        await store.send(.tapSubmit) { $0.dialog = .saveConfirm }
        store.finish()
    }

    @Test("L3 — 안내가 떠 있는 사이 나가려 하거나 이름을 지우면 저장 확인을 띄우지 않는다")
    func noticeExpired_doesNotInterrupt() async {
        let leaving = await sheetStore(StubCreateRoomUseCase(), StubRoomCreationGate(result: .signedIn))
        await signIn(leaving)
        await leaving.send(.tapBack) {
            $0.signInNotice = nil
            $0.dialog = .cancelConfirm
        }
        await leaving.send(.signInNoticeExpired)
        leaving.finish()

        let cleared = await sheetStore(StubCreateRoomUseCase(), StubRoomCreationGate(result: .signedIn))
        await signIn(cleared)
        await cleared.send(.roomNameChanged("")) { $0.roomName = "" }
        await cleared.send(.signInNoticeExpired) { $0.signInNotice = nil }
        cleared.finish()
    }

    @Test("L3 — A안은 폼이 열리며 완료 안내만 띄운다. 그 사이 이름을 적어도 저장 확인으로 이어지지 않는다")
    func completedBeforeForm_showsNoticeOnly() async {
        let store = FormStore(
            RoomFormState(signIn: .completed(.apple)),
            reduce: roomFormReducer(.create(create: StubCreateRoomUseCase(), signIn: .completed(.apple)))
        )
        #expect(store.currentState.signInNotice == RoomFormSignInNotice(provider: .apple, resumesSubmit: false))
        #expect(store.currentState.requiresSignIn == false)
        await store.send(.roomNameChanged("야호")) { $0.roomName = "야호" }
        await store.send(.signInNoticeExpired) { $0.signInNotice = nil }
        await store.send(.tapSubmit) { $0.dialog = .saveConfirm }
        store.finish()
    }
}
