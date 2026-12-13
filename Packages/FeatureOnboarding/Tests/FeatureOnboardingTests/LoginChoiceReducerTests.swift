import Domain
import MVITestSupport
import Testing
@testable import FeatureOnboarding

@MainActor
struct LoginChoiceReducerTests {
    @Test("L1 — 기본 노출 provider 는 카카오·Apple 이다")
    func defaultProviders_areKakaoAndApple() {
        #expect(LoginChoiceState().providers == [.kakao, .apple])
    }

    @Test("L3 — 신규 회원으로 로그인하면 프로필 설정으로 보낸다")
    func signIn_newMember_navigatesToProfileSetup() async {
        let store = TestStore(LoginChoiceState(), reduce: loginChoiceReducer(signIn: StubSignIn(outcome: .newMember)))

        await store.send(.tapSignIn(.kakao)) {
            $0.signingIn = .kakao
        }
        await store.receive(.signedIn(.newMember)) {
            $0.signingIn = nil
        }
        store.receiveNavigation(.didSignInAsNewMember)
        store.finish()
    }

    @Test("L3 — 기존 회원으로 로그인하면 기존 계정으로 진입한다")
    func signIn_existingMember_navigatesToExistingAccount() async {
        let member = Profile(id: "user-1", nickname: "민호", avatarColor: nil, createdAt: nil)
        let store = TestStore(LoginChoiceState(), reduce: loginChoiceReducer(signIn: StubSignIn(outcome: .existingMember(member))))

        await store.send(.tapSignIn(.apple)) {
            $0.signingIn = .apple
        }
        await store.receive(.signedIn(.existingMember(member))) {
            $0.signingIn = nil
        }
        store.receiveNavigation(.didSignInAsExistingMember)
        store.finish()
    }

    @Test("L3 — 로그인이 실패하면 실패를 알리고 다시 시도하면 지운다")
    func signIn_failure_showsErrorThenClearsOnRetry() async {
        let store = TestStore(LoginChoiceState(), reduce: loginChoiceReducer(signIn: FailingSignIn()))

        await store.send(.tapSignIn(.google)) {
            $0.signingIn = .google
        }
        await store.receive(.signInFailed) {
            $0.signingIn = nil
            $0.hasFailed = true
        }
        await store.send(.tapSignIn(.kakao)) {
            $0.signingIn = .kakao
            $0.hasFailed = false
        }
        await store.receive(.signInFailed) {
            $0.signingIn = nil
            $0.hasFailed = true
        }
        store.finish()
    }

    @Test("L2 — 취소는 실패로 보지 않는다")
    func signIn_cancelled_doesNotShowError() async {
        let store = TestStore(LoginChoiceState(), reduce: loginChoiceReducer(signIn: CancelledSignIn()))

        await store.send(.tapSignIn(.kakao)) {
            $0.signingIn = .kakao
        }
        store.finish()
    }

    @Test("L1 — 로그인 중에는 다른 선택을 받지 않는다")
    func whileSigningIn_ignoresOtherChoices() async {
        let store = TestStore(LoginChoiceState(signingIn: .kakao), reduce: loginChoiceReducer(signIn: StubSignIn(outcome: .newMember)))

        await store.send(.tapSignIn(.apple))
        await store.send(.tapBrowse)
        store.finish()
    }

    @Test("L1 — 로그인 없이 둘러보기는 비회원 흐름으로 보낸다")
    func tapBrowse_navigatesToGuestFlow() async {
        let store = TestStore(LoginChoiceState(hasFailed: true), reduce: loginChoiceReducer(signIn: StubSignIn(outcome: .newMember)))

        await store.send(.tapBrowse) {
            $0.hasFailed = false
        }
        store.receiveNavigation(.didChooseBrowse)
        store.finish()
    }

    @Test("L3 — 사용자가 소셜 로그인을 취소하면 오류 없이 다시 고를 수 있다")
    func signIn_domainCancelled_isSilentAndResetsSigningIn() async {
        let store = TestStore(LoginChoiceState(hasFailed: true), reduce: loginChoiceReducer(signIn: DomainCancelledSignIn()))

        await store.send(.tapSignIn(.apple)) {
            $0.signingIn = .apple
            $0.hasFailed = false
        }
        await store.receive(.signInCancelled) {
            $0.signingIn = nil
        }
        store.finish()
    }

    @Test("L3 — 제공자를 쓸 수 없으면 실패를 알린다", arguments: [DomainError.providerUnavailable, .invalidSocialToken, .sessionExpired])
    func signIn_domainFailure_showsError(error: DomainError) async {
        let store = TestStore(LoginChoiceState(), reduce: loginChoiceReducer(signIn: DomainFailingSignIn(error: error)))

        await store.send(.tapSignIn(.kakao)) {
            $0.signingIn = .kakao
        }
        await store.receive(.signInFailed) {
            $0.signingIn = nil
            $0.hasFailed = true
        }
        store.finish()
    }
}
