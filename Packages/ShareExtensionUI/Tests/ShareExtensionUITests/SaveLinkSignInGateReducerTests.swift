import DesignSystem
import Foundation
import MVITestSupport
import SavePostUI
import Testing
@testable import ShareExtensionUI

private let gateRooms = [
    SavePostRoom(id: "1", name: "내 방", placeCount: 3, thumbnail: .myRoom),
]

private final class SignInRecorder: @unchecked Sendable {
    var providers: [MHSocialLoginProvider] = []
}

@MainActor
struct SaveLinkSignInGateReducerTests {
    private static func makeStore(
        signedIn: Bool = false,
        result: SaveLinkSignInResult = .signedIn,
        recorder: SignInRecorder = SignInRecorder()
    ) -> TestStore<SaveLinkState, SaveLinkAction, SaveLinkNav> {
        let dependencies = SaveLinkDependencies(
            loadRooms: { gateRooms },
            save: { _, _ in },
            holdCompletion: {},
            isSignedIn: { signedIn },
            signIn: { provider in
                recorder.providers.append(provider)
                return result
            }
        )
        var state = SaveLinkState(link: SharedLinkPreview(url: URL(string: "https://example.com/p/1")!))
        state.rooms = .loaded(gateRooms)
        return TestStore(state, reduce: saveLinkReducer(dependencies))
    }

    @Test("L1 — 로그인 상태면 시트 없이 공동방 생성으로 넘어간다")
    func signedIn_proceeds() async {
        let store = Self.makeStore(signedIn: true)
        await store.send(.tapCreateSharedRoom)
        await store.receive(.signInChecked(isSignedIn: true))
        store.receiveNavigation(.createSharedRoom)
        store.finish()
    }

    @Test("L2 — 비회원은 로그인 시트를 보고, 성공하면 공동방 생성으로 이어진다")
    func guest_signInSuccess_proceeds() async {
        let recorder = SignInRecorder()
        let store = Self.makeStore(recorder: recorder)
        await store.send(.tapCreateSharedRoom)
        await store.receive(.signInChecked(isSignedIn: false)) { $0.isLoginSheetPresented = true }
        await store.send(.selectLoginProvider(.kakao)) {
            $0.isLoginSheetPresented = false
            $0.isSigningIn = true
        }
        await store.receive(.signInFinished(.signedIn)) { $0.isSigningIn = false }
        store.receiveNavigation(.createSharedRoom)
        #expect(recorder.providers == [.kakao])
        store.finish()
    }

    @Test("L3 — 로그인 시트를 닫으면 익스텐션은 닫히지 않고 시트에 머문다")
    func guest_cancel_stays() async {
        let store = Self.makeStore()
        await store.send(.tapCreateSharedRoom)
        await store.receive(.signInChecked(isSignedIn: false)) { $0.isLoginSheetPresented = true }
        await store.send(.dismissLoginSheet) {
            $0.isLoginSheetPresented = false
            $0.isSignInNoticePresented = true
        }
        await store.send(.dismissLoginSheet)
        await store.send(.dismissSignInNotice) { $0.isSignInNoticePresented = false }
        store.finish()
    }

    @Test("L3 — 로그인이 실패하면 안내만 띄우고 머문다")
    func guest_signInFailed_stays() async {
        let store = Self.makeStore(result: .failed)
        await store.send(.tapCreateSharedRoom)
        await store.receive(.signInChecked(isSignedIn: false)) { $0.isLoginSheetPresented = true }
        await store.send(.selectLoginProvider(.apple)) {
            $0.isLoginSheetPresented = false
            $0.isSigningIn = true
        }
        await store.receive(.signInFinished(.failed)) {
            $0.isSigningIn = false
            $0.isSignInNoticePresented = true
        }
        store.finish()
    }

    @Test("L1 — 로그인 진행 중에는 닫기를 막는다")
    func close_blockedWhileSigningIn() async {
        var state = SaveLinkState(link: SharedLinkPreview(url: URL(string: "https://example.com/p/1")!))
        state.rooms = .loaded(gateRooms)
        state.isSigningIn = true
        let store = TestStore(state, reduce: saveLinkReducer(SaveLinkDependencies(
            loadRooms: { gateRooms },
            save: { _, _ in },
            holdCompletion: {},
            isSignedIn: { false },
            signIn: { _ in .signedIn }
        )))
        await store.send(.tapClose)
        await store.send(.tapCreateSharedRoom)
        store.finish()
    }
}
