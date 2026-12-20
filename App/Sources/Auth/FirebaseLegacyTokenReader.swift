import Data
import Domain
import FirebaseAuth
import Networking

struct FirebaseLegacyTokenReader: Sendable {
    init() {}

    var hasUser: Bool {
        Auth.auth().currentUser != nil
    }

    func currentIDToken(forcingRefresh: Bool = false) async -> String? {
        guard let user = Auth.auth().currentUser else { return nil }
        return try? await user.getIDTokenResult(forcingRefresh: forcingRefresh).token
    }

    func signInAnonymously() async throws {
        do {
            _ = try await Auth.auth().signInAnonymously()
        } catch {
            let isNetwork = (error as NSError).code == AuthErrorCode.networkError.rawValue
            throw isNetwork ? DomainError.networkUnavailable : DomainError.sessionUnavailable
        }
    }

    func signOut() throws {
        try Auth.auth().signOut()
    }
}

/// 메인에서 쓰던 꾹 세션이 끝났다는 신호. 앱 루트(`AppCoordinator`)가 받아 로그인 화면으로 되돌린다.
///
/// 보내는 곳은 둘이다 — 로그아웃·탈퇴(``LegacyMigratingAuthSessionRepository/signOut()``)와
/// 토큰 갱신의 최종 실패(``LegacyFallbackAuthTokenProvider``).
@MainActor
final class SessionEvents {
    var onEnded: (() -> Void)?

    nonisolated init() {}

    nonisolated func postEnded() {
        Task { @MainActor in self.onEnded?() }
    }

    /// 앱이 메인(탭)에 있는가. 온보딩 밖에서 로그인했는지 가리는 데 쓴다(``InAppSignInGuard``).
    var isInMain: () -> Bool = { false }

    func inMain() -> Bool { isInMain() }
}

/// 메인에서 로그인했는데 프로필 없는 새 계정이 됐으면, 그 계정을 버리고 로그인 화면으로 보낸다.
///
/// 앱 안 로그인은 쓰던 세션을 넘겨 그 계정을 회원으로 만들므로(`AuthSessionRepositoryImpl.signIn`)
/// 프로필이 그대로 있다. 새 계정이 나왔다는 건 넘길 세션이 이미 없었다는 뜻이고, 프로필이 없어
/// 메인에서는 어떤 요청도 통하지 않는다. 위키 2026-12-19 「비회원 기록 이전과 계정 전환」:
/// "세션을 더는 갱신할 수 없음 → 이전 기록은 숨기고 로그인과 둘러보기를 다시 보여 준다."
///
/// 온보딩의 로그인은 새 계정이면 프로필 설정으로 가는 게 정상이라 그대로 통과시킨다.
struct InAppSignInGuard: SocialSignInUseCase {
    let base: SocialSignInUseCase
    let signOut: SignOutUseCase
    let events: SessionEvents

    func execute(provider: SocialProvider) async throws -> SocialSignInOutcome {
        let outcome = try await base.execute(provider: provider)
        guard outcome == .newMember, await events.inMain() else { return outcome }
        // 로그아웃이 토큰을 지우고 세션 종료를 알린다(`LegacyMigratingAuthSessionRepository.signOut`).
        try? await signOut.execute()
        throw DomainError.sessionExpired
    }
}

struct LegacyFallbackAuthTokenProvider: AuthTokenProvider {
    let primary: AuthTokenProvider
    let legacy: FirebaseLegacyTokenReader
    /// 갱신 최종 실패를 알아채려고 본다. 공유 익스텐션처럼 신호가 필요 없는 곳은 비워 둔다.
    var store: AuthTokenStore? = nil
    var events: SessionEvents? = nil

    func token() async -> String? {
        let hadSession = store?.load() != nil
        if let token = await primary.token() { return token }
        reportIfSessionLost(hadSession)
        return await legacy.currentIDToken()
    }

    func refreshedToken() async -> String? {
        let hadSession = store?.load() != nil
        if let token = await primary.refreshedToken() { return token }
        reportIfSessionLost(hadSession)
        return await legacy.currentIDToken(forcingRefresh: true)
    }

    /// 토큰을 못 받았는데 저장소까지 비었으면 갱신이 **최종** 실패한 것이다 — refresher 는
    /// `INVALID_REFRESH_TOKEN` 과 refresh 만료일 때만 저장소를 비운다. 통신 오류는 토큰만 못 주고
    /// 저장소를 남기므로 여기 걸리지 않는다(위키 2026-12-15: 일시적인 통신 장애와 구분한다).
    private func reportIfSessionLost(_ hadSession: Bool) {
        guard hadSession, let store, store.load() == nil else { return }
        events?.postEnded()
    }
}

struct LegacyMigratingAuthSessionRepository: AuthSessionRepository {
    let base: AuthSessionRepository
    let legacy: FirebaseLegacyTokenReader
    var events: SessionEvents? = nil

    func hasSession() async -> Bool {
        if await base.hasSession() { return true }
        return legacy.hasUser
    }

    func restoreSession() async throws -> Bool {
        if try await base.restoreSession() {
            try? legacy.signOut()
            return true
        }
        return legacy.hasUser
    }

    func startGuest() async throws {
        do {
            try await base.startGuest()
            try? legacy.signOut()
        } catch DomainError.networkUnavailable {
            throw DomainError.networkUnavailable
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            if !legacy.hasUser {
                try await legacy.signInAnonymously()
            }
        }
    }

    func signIn(with credential: SocialCredential) async throws {
        try await base.signIn(with: credential)
        try? legacy.signOut()
    }

    /// 서버 로그아웃이 실패해도 로컬 토큰은 지워지므로(`AuthSessionRepositoryImpl.signOut`)
    /// 결과와 상관없이 세션 종료를 알린다. 회원 탈퇴도 이 경로로 끝난다(`DefaultWithdrawUseCase`).
    func signOut() async throws {
        defer {
            try? legacy.signOut()
            events?.postEnded()
        }
        try await base.signOut()
    }
}
