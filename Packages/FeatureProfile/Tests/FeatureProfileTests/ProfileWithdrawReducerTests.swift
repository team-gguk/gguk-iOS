import MVITestSupport
import Testing
@testable import FeatureProfile

@MainActor
struct ProfileWithdrawReducerTests {
    private func makeStore(
        session: ProfileAccountSession = StubAccountSession()
    ) -> TestStore<ProfileWithdrawState, ProfileWithdrawAction, ProfileWithdrawNav> {
        TestStore(ProfileWithdrawState(), reduce: profileWithdrawReducer(accountSession: session))
    }

    @Test("L1 — 동의 전에는 탈퇴하기가 비활성이고 눌러도 확인창이 뜨지 않는다")
    func tapWithdraw_beforeAgreement_isIgnored() async {
        let store = makeStore()

        #expect(!store.currentState.isWithdrawEnabled)
        await store.send(.tapWithdraw)

        store.finish()
    }

    @Test("L1 — 동의 체크는 토글된다")
    func toggleAgreement_toggles() async {
        let store = makeStore()

        await store.send(.toggleAgreement) { $0.isAgreed = true }
        #expect(store.currentState.isWithdrawEnabled)
        await store.send(.toggleAgreement) { $0.isAgreed = false }

        store.finish()
    }

    @Test("L2 — 확인창의 취소는 화면에 머문다")
    func dismissConfirmDialog_staysOnScreen() async {
        let store = makeStore()

        await store.send(.toggleAgreement) { $0.isAgreed = true }
        await store.send(.tapWithdraw) { $0.isConfirmDialogPresented = true }
        await store.send(.dismissConfirmDialog) { $0.isConfirmDialogPresented = false }

        store.finish()
    }

    @Test("L3 — 탈퇴에 성공하면 완료를 알린다")
    func confirmWithdraw_success_finishes() async {
        let store = makeStore()

        await store.send(.toggleAgreement) { $0.isAgreed = true }
        await store.send(.tapWithdraw) { $0.isConfirmDialogPresented = true }
        await store.send(.confirmWithdraw) {
            $0.isConfirmDialogPresented = false
            $0.isWithdrawing = true
        }
        await store.receive(.withdrawn) { $0.isWithdrawing = false }
        store.receiveNavigation(.didWithdraw)

        store.finish()
    }

    @Test("L3 — 탈퇴에 실패하면 동의를 유지한 채 화면에 머문다")
    func confirmWithdraw_failure_staysOnScreen() async {
        let store = makeStore(session: StubAccountSession(withdrawFails: true))

        await store.send(.toggleAgreement) { $0.isAgreed = true }
        await store.send(.tapWithdraw) { $0.isConfirmDialogPresented = true }
        await store.send(.confirmWithdraw) {
            $0.isConfirmDialogPresented = false
            $0.isWithdrawing = true
        }
        await store.receive(.withdrawFailed) { $0.isWithdrawing = false }

        #expect(store.currentState.isWithdrawEnabled)
        store.finish()
    }

    @Test("L2 — 뒤로는 back nav 로 나간다")
    func tapBack_navigatesBack() async {
        let store = makeStore()

        await store.send(.tapBack)
        store.receiveNavigation(.back)

        store.finish()
    }
}

@MainActor
struct ProfileWithdrawCoordinatorTests {
    @Test("withdraw nav → 회원 탈퇴 route 가 push 된다")
    func withdraw_pushesRoute() {
        let coord = ProfileCoordinator(deps: StubProfileDeps())
        let account = ProfileAccount(linkedProviders: [.kakao])
        coord.handle(ProfileMainNav.pushAccountInfo(account))

        coord.handle(ProfileAccountInfoNav.withdraw)

        #expect(coord.path == [.accountInfo(account), .withdraw])
    }

    @Test("didWithdraw nav → 루트로 돌아가 비회원 상태와 탈퇴 스낵바를 보인다")
    func didWithdraw_popsAndShowsGuest() {
        var deps = StubProfileDeps()
        deps.accountSession = StubAccountSession(account: ProfileAccount(linkedProviders: [.kakao]))
        let coord = ProfileCoordinator(deps: deps)
        coord.handle(ProfileMainNav.pushAccountInfo(ProfileAccount(linkedProviders: [.kakao])))
        coord.handle(ProfileAccountInfoNav.withdraw)

        coord.handle(ProfileWithdrawNav.didWithdraw)

        #expect(coord.path.isEmpty)
        #expect(coord.profileMainStore().state.account == nil)
        #expect(coord.profileMainStore().state.toast == .withdrawn)
    }

    @Test("back nav → 계정 정보로 돌아간다")
    func back_pops() {
        let coord = ProfileCoordinator(deps: StubProfileDeps())
        let account = ProfileAccount(linkedProviders: [.kakao])
        coord.handle(ProfileMainNav.pushAccountInfo(account))
        coord.handle(ProfileAccountInfoNav.withdraw)

        coord.handle(ProfileWithdrawNav.back)

        #expect(coord.path == [.accountInfo(account)])
    }
}

@MainActor
struct ProfileMainWithdrawnReducerTests {
    @Test("L1 — 탈퇴 완료를 받으면 비회원이 되고 탈퇴 스낵바가 뜬다")
    func withdrawn_becomesGuest() async {
        let store = TestStore(
            ProfileMainState(account: ProfileAccount(linkedProviders: [.kakao])),
            reduce: profileMainReducer(
                fetchProfile: StubFetchProfileUseCase(),
                notification: StubNotificationSettingUseCase(),
                location: StubLocationSettingUseCase(),
                accountSession: StubAccountSession()
            )
        )

        await store.send(.withdrawn) {
            $0.account = nil
            $0.toastID = 1
            $0.toast = .withdrawn
        }

        store.finish()
    }
}
