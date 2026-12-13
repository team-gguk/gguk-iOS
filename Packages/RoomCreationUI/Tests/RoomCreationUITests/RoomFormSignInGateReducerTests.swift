import Domain
import Foundation
import MVITestSupport
import Testing
@testable import RoomCreationUI

final class StubRoomFormSignInGate: FetchProfileUseCase, SocialSignInUseCase, @unchecked Sendable {
    var signedIn: Bool
    var result: RoomFormSignInResult
    var error: DomainError?
    private(set) var receivedProvider: SocialProvider?

    init(signedIn: Bool = false, result: RoomFormSignInResult = .signedIn, error: DomainError? = nil) {
        self.signedIn = signedIn
        self.result = result
        self.error = error
    }

    var gate: RoomFormSignInGate { RoomFormSignInGate(fetchProfile: self, signIn: self) }

    func execute() async throws -> Profile {
        let identities = signedIn ? [LinkedIdentity(provider: .kakao, linkedAt: Date(timeIntervalSince1970: 0))] : []
        return Profile(id: "user-1", nickname: "민호", avatarColor: nil, createdAt: nil, identities: identities)
    }

    func execute(provider: SocialProvider) async throws -> SocialSignInOutcome {
        receivedProvider = provider
        if let error { throw error }
        switch result {
        case .signedIn: return .newMember
        case .cancelled: throw DomainError.signInCancelled
        case .failed: throw DomainError.providerUnavailable
        }
    }
}

@MainActor
struct RoomFormSignInGateReducerTests {
    private func filledStore(
        gate: StubRoomFormSignInGate,
        create: StubCreateRoomUseCase = StubCreateRoomUseCase()
    ) async -> TestStore<RoomFormState, RoomFormAction, RoomFormNav> {
        let store = TestStore(RoomFormState(), reduce: roomFormReducer(.create(create: create, signInGate: gate.gate)))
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

    @Test("L3 — 도메인 오류는 사용자 취소만 취소로, 나머지는 실패로 옮긴다")
    func domainErrors_mapToResult() async {
        let cases: [(DomainError, RoomFormSignInResult)] = [
            (.signInCancelled, .cancelled),
            (.providerUnavailable, .failed),
            (.invalidSocialToken, .failed),
            (.sessionExpired, .failed),
        ]
        for (error, expected) in cases {
            let gate = StubRoomFormSignInGate(error: error)
            #expect(await gate.gate.signIn(with: .kakao) == expected)
        }
    }

    @Test("L1 — 프로필을 읽지 못하면 비로그인으로 본다")
    func fetchFailure_isNotSignedIn() async {
        struct Failing: FetchProfileUseCase {
            func execute() async throws -> Profile { throw DomainError.profileFetchFailed }
        }
        let gate = RoomFormSignInGate(fetchProfile: Failing(), signIn: StubRoomFormSignInGate())
        #expect(await gate.isSignedIn() == false)
    }
}
