import DesignSystem
import MVITestSupport
import Testing
@testable import FeatureProfile

@MainActor
struct ProfileAccountLinkReducerTests {
    private func makeStore(
        linked: [MHSocialLoginProvider],
        session: StubAccountSession? = nil
    ) -> TestStore<ProfileAccountInfoState, ProfileAccountInfoAction, ProfileAccountInfoNav> {
        let account = ProfileAccount(linkedProviders: linked)
        return TestStore(
            ProfileAccountInfoState(account: account),
            reduce: profileAccountInfoReducer(accountSession: session ?? StubAccountSession(account: account))
        )
    }

    @Test("L1 — 추가 시트에는 아직 연결하지 않은 로그인 방법만 나온다")
    func linkableProviders_excludeLinked() {
        let state = ProfileAccountInfoState(account: ProfileAccount(linkedProviders: [.kakao]))

        #expect(state.linkableProviders == [.apple])
        #expect(state.canAddLoginMethod)
        #expect(!ProfileAccountInfoState(account: ProfileAccount(linkedProviders: [.kakao, .apple])).canAddLoginMethod)
    }

    @Test("L1 — 하나 남은 로그인 방법은 해제할 수 없다")
    func canUnlink_blocksLastMethod() {
        let single = ProfileAccountInfoState(account: ProfileAccount(linkedProviders: [.kakao]))
        let multi = ProfileAccountInfoState(account: ProfileAccount(linkedProviders: [.kakao, .apple]))

        #expect(!single.canUnlink(.kakao))
        #expect(multi.canUnlink(.kakao))
        #expect(!single.canUnlink(.apple))
    }

    @Test("L2 — 로그인 방법을 추가하면 시트가 닫히고 연결됨이 반영된다")
    func link_success() async {
        let store = makeStore(linked: [.kakao])
        let linked = ProfileAccount(linkedProviders: [.kakao, .apple])

        await store.send(.tapAddLoginMethod) { $0.isLinkSheetPresented = true }
        await store.send(.selectLinkProvider(.apple)) { $0.isUpdatingLink = true }
        await store.receive(.linked(linked)) {
            $0.isUpdatingLink = false
            $0.isLinkSheetPresented = false
            $0.account = linked
        }
        store.receiveNavigation(.accountChanged(linked))

        store.finish()
    }

    @Test("L2 — 연결에 실패하면 시트를 유지한다")
    func link_failure_keepsSheet() async {
        let store = makeStore(linked: [.kakao], session: StubAccountSession(linkFails: true))

        await store.send(.tapAddLoginMethod) { $0.isLinkSheetPresented = true }
        await store.send(.selectLinkProvider(.apple)) { $0.isUpdatingLink = true }
        await store.receive(.linkFailed) { $0.isUpdatingLink = false }
        await store.send(.dismissLinkSheet) { $0.isLinkSheetPresented = false }

        store.finish()
    }

    @Test("L1 — 이미 연결된 방법을 고르거나 모두 연결된 상태의 추가는 무시된다")
    func link_ignoresLinkedProvider() async {
        let store = makeStore(linked: [.kakao, .apple])

        await store.send(.tapAddLoginMethod)
        await store.send(.selectLinkProvider(.kakao))

        store.finish()
    }

    @Test("L2 — 해제 확인 후 성공하면 해당 방법이 빠진다")
    func unlink_success() async {
        let store = makeStore(linked: [.kakao, .apple])
        let remaining = ProfileAccount(linkedProviders: [.apple])

        await store.send(.tapUnlink(.kakao)) { $0.unlinkTarget = .kakao }
        await store.send(.confirmUnlink) {
            $0.unlinkTarget = nil
            $0.isUpdatingLink = true
        }
        await store.receive(.unlinked(remaining)) {
            $0.isUpdatingLink = false
            $0.account = remaining
        }
        store.receiveNavigation(.accountChanged(remaining))

        store.finish()
    }

    @Test("L2 — 해제 다이얼로그의 취소는 아무것도 바꾸지 않는다")
    func unlink_cancel() async {
        let store = makeStore(linked: [.kakao, .apple])

        await store.send(.tapUnlink(.apple)) { $0.unlinkTarget = .apple }
        await store.send(.dismissUnlinkDialog) { $0.unlinkTarget = nil }

        store.finish()
    }

    @Test("L2 — 해제에 실패하면 연결 상태를 유지한다")
    func unlink_failure() async {
        let store = makeStore(linked: [.kakao, .apple], session: StubAccountSession(unlinkFails: true))

        await store.send(.tapUnlink(.kakao)) { $0.unlinkTarget = .kakao }
        await store.send(.confirmUnlink) {
            $0.unlinkTarget = nil
            $0.isUpdatingLink = true
        }
        await store.receive(.unlinkFailed) { $0.isUpdatingLink = false }

        store.finish()
    }

    @Test("L3 — 마지막 로그인 방법의 해제 요청은 다이얼로그도 띄우지 않는다")
    func unlink_lastMethod_isBlocked() async {
        let store = makeStore(linked: [.kakao])

        await store.send(.tapUnlink(.kakao))
        await store.send(.confirmUnlink)

        store.finish()
    }
}

@MainActor
struct ProfileAccountLinkCoordinatorTests {
    @Test("accountChanged nav → 마이페이지 계정이 갱신되고 화면은 머문다")
    func accountChanged_updatesMain() {
        var deps = StubProfileDeps()
        deps.accountSession = StubAccountSession(account: ProfileAccount(linkedProviders: [.kakao]))
        let coord = ProfileCoordinator(deps: deps)
        coord.handle(ProfileMainNav.pushAccountInfo(ProfileAccount(linkedProviders: [.kakao])))
        let linked = ProfileAccount(linkedProviders: [.kakao, .apple])

        coord.handle(ProfileAccountInfoNav.accountChanged(linked))

        #expect(coord.path.count == 1)
        #expect(coord.profileMainStore().state.account == linked)
    }
}
