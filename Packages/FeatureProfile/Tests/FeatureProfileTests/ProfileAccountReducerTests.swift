import Domain
import MVITestSupport
import Testing
@testable import FeatureProfile

@MainActor
struct ProfileMainAccountReducerTests {
    private func makeStore(
        account: ProfileAccount? = nil,
        session: StubAccountSession = StubAccountSession()
    ) -> TestStore<ProfileMainState, ProfileMainAction, ProfileMainNav> {
        TestStore(
            ProfileMainState(account: account),
            reduce: profileMainReducer(
                fetchProfile: StubFetchProfileUseCase(),
                notification: StubNotificationSettingUseCase(),
                location: StubLocationSettingUseCase(),
                signIn: session.signIn
            )
        )
    }

    @Test("L1 — 비회원이 배너를 누르면 로그인 시트가 뜬다")
    func tapLoginBanner_presentsSheet() async {
        let store = makeStore()

        await store.send(.tapLoginBanner) { $0.isLoginSheetPresented = true }
        await store.send(.dismissLoginSheet) { $0.isLoginSheetPresented = false }

        store.finish()
    }

    @Test("L1 — 로그인 상태에서는 배너 탭이 무시된다")
    func tapLoginBanner_whenSignedIn_isIgnored() async {
        let store = makeStore(account: ProfileAccount(linkedProviders: [.kakao]))

        await store.send(.tapLoginBanner)

        store.finish()
    }

    @Test("L2 — 로그인에 성공하면 시트가 닫히고 완료 스낵바가 뜬다")
    func selectProvider_success_signsIn() async {
        let store = makeStore()

        await store.send(.tapLoginBanner) { $0.isLoginSheetPresented = true }
        await store.send(.selectLoginProvider(.kakao)) { $0.isSigningIn = true }
        await store.receive(.signedIn(ProfileAccount(linkedProviders: [.kakao]))) {
            $0.isSigningIn = false
            $0.isLoginSheetPresented = false
            $0.account = ProfileAccount(linkedProviders: [.kakao])
            $0.toastID = 1
            $0.toast = .signedIn
        }
        await store.send(.dismissToast(1)) { $0.toast = nil }

        store.finish()
    }

    @Test("L2 — 로그인에 실패하면 시트를 유지한다")
    func selectProvider_failure_keepsSheet() async {
        let store = makeStore(session: StubAccountSession(signInError: .providerUnavailable))

        await store.send(.tapLoginBanner) { $0.isLoginSheetPresented = true }
        await store.send(.selectLoginProvider(.apple)) { $0.isSigningIn = true }
        await store.receive(.signInFailed) { $0.isSigningIn = false }

        #expect(store.currentState.isLoginSheetPresented)
        store.finish()
    }

    @Test("L1 — 지난 스낵바의 닫기는 새 스낵바를 지우지 않는다")
    func dismissStaleToast_isIgnored() async {
        let store = makeStore(account: ProfileAccount(linkedProviders: [.kakao]))

        await store.send(.signedOut) {
            $0.account = nil
            $0.toastID = 1
            $0.toast = .signedOut
        }
        await store.send(.dismissToast(0))

        store.finish()
    }

    @Test("L2 — 계정 정보는 로그인 상태에서만 계정을 싣고 이동한다")
    func tapAccountInfo_navigatesWithAccount() async {
        let account = ProfileAccount(linkedProviders: [.kakao])
        let store = makeStore(account: account)

        await store.send(.tapAccountInfo)
        store.receiveNavigation(.pushAccountInfo(account))

        store.finish()
    }

    @Test("L1 — 비회원의 계정 정보 탭은 무시된다")
    func tapAccountInfo_whenGuest_isIgnored() async {
        let store = makeStore()

        await store.send(.tapAccountInfo)

        store.finish()
    }
}

@MainActor
struct ProfileAccountInfoReducerTests {
    private func makeStore(
        session: StubAccountSession = StubAccountSession()
    ) -> TestStore<ProfileAccountInfoState, ProfileAccountInfoAction, ProfileAccountInfoNav> {
        TestStore(
            ProfileAccountInfoState(account: ProfileAccount(linkedProviders: [.kakao])),
            reduce: profileAccountInfoReducer(link: session.link, unlink: session.unlink, signOut: session.signOut)
        )
    }

    @Test("L1 — 연결된 로그인 방법만 연결됨으로 판정한다")
    func isLinked_reflectsAccount() {
        let state = ProfileAccountInfoState(account: ProfileAccount(linkedProviders: [.kakao]))

        #expect(state.isLinked(.kakao))
        #expect(!state.isLinked(.apple))
    }

    @Test("L2 — 로그아웃 확인 후 성공하면 완료를 알린다")
    func confirmLogout_success_finishes() async {
        let store = makeStore()

        await store.send(.tapLogout) { $0.isLogoutDialogPresented = true }
        await store.send(.confirmLogout) {
            $0.isLogoutDialogPresented = false
            $0.isSigningOut = true
        }
        await store.receive(.signedOut) { $0.isSigningOut = false }
        store.receiveNavigation(.didSignOut)

        store.finish()
    }

    @Test("L2 — 로그아웃 다이얼로그의 취소는 아무 데도 보내지 않는다")
    func dismissLogoutDialog_navigatesNowhere() async {
        let store = makeStore()

        await store.send(.tapLogout) { $0.isLogoutDialogPresented = true }
        await store.send(.dismissLogoutDialog) { $0.isLogoutDialogPresented = false }

        store.finish()
    }

    @Test("L2 — 로그아웃에 실패하면 화면에 머문다")
    func confirmLogout_failure_staysOnScreen() async {
        let store = makeStore(session: StubAccountSession(signOutError: .sessionExpired))

        await store.send(.tapLogout) { $0.isLogoutDialogPresented = true }
        await store.send(.confirmLogout) {
            $0.isLogoutDialogPresented = false
            $0.isSigningOut = true
        }
        await store.receive(.signOutFailed) { $0.isSigningOut = false }

        store.finish()
    }

    @Test("L2 — 뒤로·회원 탈퇴는 각자의 nav 로 나간다")
    func rows_navigate() async {
        let store = makeStore()

        await store.send(.tapBack)
        store.receiveNavigation(.back)
        await store.send(.tapWithdraw)
        store.receiveNavigation(.withdraw)

        store.finish()
    }
}

@MainActor
struct ProfileAccountCoordinatorTests {
    @Test("pushAccountInfo nav → 계정 정보 route 가 push 된다")
    func pushAccountInfo_pushesRoute() {
        let coord = ProfileCoordinator(deps: StubProfileDeps())
        let account = ProfileAccount(linkedProviders: [.kakao])

        coord.handle(ProfileMainNav.pushAccountInfo(account))

        #expect(coord.path == [.accountInfo(account)])
    }

    @Test("didSignOut nav → 루트로 돌아가 비회원 상태와 스낵바를 보인다")
    func didSignOut_popsAndSignsOut() {
        var deps = StubProfileDeps()
        deps.lastKnownProfile = StubLastKnownProfileUseCase(profile: .stub(linked: [.kakao]))
        let coord = ProfileCoordinator(deps: deps)
        coord.handle(ProfileMainNav.pushAccountInfo(ProfileAccount(linkedProviders: [.kakao])))

        coord.handle(ProfileAccountInfoNav.didSignOut)

        #expect(coord.path.isEmpty)
        #expect(coord.profileMainStore().state.account == nil)
        #expect(coord.profileMainStore().state.toast == .signedOut)
    }

    @Test("마이페이지 Store 는 현재 계정 상태로 시작한다")
    func profileMainStore_seedsAccount() {
        var deps = StubProfileDeps()
        deps.lastKnownProfile = StubLastKnownProfileUseCase(profile: .stub(linked: [.apple]))

        #expect(ProfileCoordinator(deps: deps).profileMainStore().state.isSignedIn)
    }
}

@MainActor
struct ProfileMainDomainAuthReducerTests {
    private func makeStore(
        account: ProfileAccount? = nil,
        fetchProfile: FetchProfileUseCase = StubFetchProfileUseCase(),
        signIn: SocialSignInUseCase = StubSocialSignIn()
    ) -> TestStore<ProfileMainState, ProfileMainAction, ProfileMainNav> {
        TestStore(
            ProfileMainState(account: account),
            reduce: profileMainReducer(
                fetchProfile: fetchProfile,
                notification: StubNotificationSettingUseCase(),
                location: StubLocationSettingUseCase(),
                signIn: signIn
            )
        )
    }

    @Test("L3 — 사용자가 소셜 로그인을 취소하면 오류 없이 시트에 머문다")
    func signInCancelled_isSilent() async {
        let store = makeStore(signIn: StubSocialSignIn(error: .signInCancelled))

        await store.send(.tapLoginBanner) { $0.isLoginSheetPresented = true }
        await store.send(.selectLoginProvider(.kakao)) { $0.isSigningIn = true }
        await store.receive(.signInCancelled) { $0.isSigningIn = false }

        #expect(store.currentState.toast == nil)
        store.finish()
    }

    @Test("L2 — 제공자를 쓸 수 없으면 실패로 처리하고 시트를 유지한다")
    func providerUnavailable_failsKeepingSheet() async {
        let store = makeStore(signIn: StubSocialSignIn(error: .providerUnavailable))

        await store.send(.tapLoginBanner) { $0.isLoginSheetPresented = true }
        await store.send(.selectLoginProvider(.apple)) { $0.isSigningIn = true }
        await store.receive(.signInFailed) { $0.isSigningIn = false }

        store.finish()
    }

    @Test("L2 — 신규 회원으로 로그인하면 프로필을 다시 읽어 연결 수단을 반영한다")
    func newMember_refetchesProfile() async {
        let store = makeStore(
            fetchProfile: StubFetchProfileUseCase(profile: .stub(linked: [.apple])),
            signIn: StubSocialSignIn(outcome: .newMember)
        )
        let account = ProfileAccount(linkedProviders: [.apple])

        await store.send(.tapLoginBanner) { $0.isLoginSheetPresented = true }
        await store.send(.selectLoginProvider(.apple)) { $0.isSigningIn = true }
        await store.receive(.signedIn(account)) {
            $0.isSigningIn = false
            $0.isLoginSheetPresented = false
            $0.account = account
            $0.toastID = 1
            $0.toast = .signedIn
        }

        store.finish()
    }

    @Test("L2 — 로그인했는데 프로필이 여전히 비회원이면 실패로 본다")
    func signedInButGuest_fails() async {
        let store = makeStore(signIn: StubSocialSignIn(outcome: .existingMember(.stub())))

        await store.send(.tapLoginBanner) { $0.isLoginSheetPresented = true }
        await store.send(.selectLoginProvider(.kakao)) { $0.isSigningIn = true }
        await store.receive(.signInFailed) { $0.isSigningIn = false }

        store.finish()
    }

    @Test("L1 — 프로필을 읽으면 연결 수단으로 로그인 상태를 맞춘다")
    func profileLoaded_syncsAccount() async {
        let store = makeStore()
        let linked = Profile.stub(linked: [.kakao, .apple])

        await store.send(.profileLoaded(linked)) {
            $0.nickname = linked.nickname
            $0.avatarColor = linked.avatarColor
            $0.account = ProfileAccount(linkedProviders: [.kakao, .apple])
        }
        await store.send(.profileLoaded(.stub())) { $0.account = nil }

        store.finish()
    }
}
