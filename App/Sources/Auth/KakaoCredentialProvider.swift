import Domain
import KakaoSDKAuth
import KakaoSDKCommon
import KakaoSDKUser
import Logging
import UIKit

/// 카카오 로그인으로 ID 토큰을 받아 온다.
///
/// 카카오톡이 있으면 카카오톡으로, 없으면 앱 안의 웹 로그인 창(카카오계정)으로 로그인한다.
/// ID 토큰은 콘솔의 OpenID Connect 가 켜져 있어야 나온다 — 꺼지면 `invalidSocialToken` 으로 실패한다.
@MainActor
final class KakaoCredentialProvider: SocialCredentialProviding {
    private struct Attempt {
        let id: UUID
        let continuation: CheckedContinuation<SocialCredential, Error>
    }

    /// 카카오톡에서 응답 없이 돌아온 뒤, 결과 URL 을 기다려 주는 시간.
    /// 결과 URL 은 앱이 다시 활성화될 때 함께 온다고 보고 잡은 값이다 — SDK 가 보장하는 값이 아니라,
    /// 이보다 늦게 오는 기기가 있으면 정상 로그인이 취소로 끝난다(실기기 확인 대상).
    private static let returnGrace: Duration = .milliseconds(1500)

    private var attempt: Attempt?
    private var returnWatch: Task<Void, Never>?

    func credential() async throws -> SocialCredential {
        guard KakaoLogin.isConfigured else { throw DomainError.providerUnavailable }
        if let pending = attempt {
            finish(pending.id, .failure(DomainError.signInCancelled))
        }
        return try await withCheckedThrowingContinuation { continuation in
            let id = UUID()
            attempt = Attempt(id: id, continuation: continuation)
            loginWithTalk(id)
        }
    }

    // MARK: - 로그인 경로

    private func loginWithTalk(_ id: UUID) {
        watchReturnWithoutAnswer(id)
        // `.UniversalLinkOnly`: 카카오톡이 없으면 Safari 로 내보내지 않고 `.NotSupported` 를 돌려준다.
        // 기본값(`.UniversalLink`)은 Safari 로 넘어가 버려 앱 안에서 웹 로그인으로 이어 갈 수 없다.
        UserApi.shared.loginWithKakaoTalk(launchMethod: .UniversalLinkOnly) { @Sendable [weak self] token, error in
            let outcome = Outcome(token: token, error: error)
            Task { @MainActor in self?.talkDidFinish(id, outcome) }
        }
    }

    private func talkDidFinish(_ id: UUID, _ outcome: Outcome) {
        guard attempt?.id == id else {
            // 이미 취소로 끝낸 시도에 성공 결과가 왔다 — 사용자는 승인했는데 로그인 화면에 남는다.
            // 이 로그가 자주 보이면 `returnGrace` 가 실기기에서 짧다는 신호다.
            if case .idToken = outcome { Log.warning("취소로 끝낸 카카오 로그인에 뒤늦은 성공 결과가 와서 버린다") }
            return
        }
        stopReturnWatch()
        if case .talkUnavailable = outcome {
            loginWithAccount(id)
        } else {
            finish(id, outcome.result)
        }
    }

    private func loginWithAccount(_ id: UUID) {
        UserApi.shared.loginWithKakaoAccount { @Sendable [weak self] token, error in
            let outcome = Outcome(token: token, error: error)
            Task { @MainActor in self?.finish(id, outcome.result) }
        }
    }

    private func finish(_ id: UUID, _ result: Result<SocialCredential, Error>) {
        guard let pending = attempt, pending.id == id else { return }
        attempt = nil
        stopReturnWatch()
        pending.continuation.resume(with: result)
    }

    // MARK: - 응답 없이 돌아온 경우

    /// 카카오톡으로 넘어갔다가 **아무 것도 하지 않고** 앱으로 돌아오면 SDK 는 결과를 주지 않는다.
    /// 그대로 두면 로그인 버튼이 로딩에서 풀리지 않으므로, 돌아온 뒤 결과 URL 이 없으면 취소로 끝낸다.
    ///
    /// 결과 URL 이 도착하면(`KakaoLogin.redirectDidArrive`) 감시를 푼다 — 그 뒤의 토큰 교환은
    /// 네트워크 왕복이라 여기서 시간으로 재면 느린 망에서 정상 로그인을 취소로 오판한다.
    private func watchReturnWithoutAnswer(_ id: UUID) {
        stopReturnWatch()
        KakaoLogin.redirectDidArrive = { [weak self] in self?.stopReturnWatch() }
        let grace = Self.returnGrace
        returnWatch = Task { [weak self] in
            // 카카오톡으로 실제로 넘어간 뒤(백그라운드)에 돌아온(활성화) 것만 센다.
            await Self.next(UIApplication.didEnterBackgroundNotification)
            while !Task.isCancelled {
                await Self.next(UIApplication.didBecomeActiveNotification)
                // 기다리는 사이 다시 카카오톡으로 가면 세던 시간을 버리고 다음 복귀부터 다시 센다 —
                // 안 그러면 잠깐 돌아왔다가 가서 승인한 로그인이 취소로 끝난다.
                let leftAgain = await withTaskGroup(of: Bool.self) { group in
                    group.addTask { await Self.next(UIApplication.willResignActiveNotification); return true }
                    group.addTask { try? await Task.sleep(for: grace); return false }
                    let first = await group.next() ?? false
                    group.cancelAll()
                    return first
                }
                guard !Task.isCancelled else { return }
                if !leftAgain {
                    self?.finish(id, .failure(DomainError.signInCancelled))
                    return
                }
            }
        }
    }

    private nonisolated static func next(_ name: Notification.Name) async {
        for await _ in NotificationCenter.default.notifications(named: name).map({ _ in }) { break }
    }

    private func stopReturnWatch() {
        returnWatch?.cancel()
        returnWatch = nil
        KakaoLogin.redirectDidArrive = nil
    }
}

/// SDK 콜백(스레드 보장 없음)의 결과를 MainActor 로 넘기기 위한 값.
private enum Outcome: Sendable {
    case idToken(String)
    case missingIDToken
    case cancelled
    case talkUnavailable
    case failed(String)

    init(token: OAuthToken?, error: Error?) {
        if let token {
            self = token.idToken.map(Outcome.idToken) ?? .missingIDToken
            return
        }
        switch error as? SdkError {
        case .ClientFailed(reason: .Cancelled, _), .AuthFailed(reason: .AccessDenied, _):
            self = .cancelled
        case .ClientFailed(reason: .NotSupported, _):
            self = .talkUnavailable
        default:
            self = .failed(error.map { String(describing: $0) } ?? "no token, no error")
        }
    }

    var result: Result<SocialCredential, Error> {
        switch self {
        case .idToken(let idToken):
            return .success(.kakao(idToken: idToken))
        case .missingIDToken:
            Log.error("카카오 로그인에 ID 토큰이 없다 — 콘솔의 OpenID Connect 설정을 확인한다")
            return .failure(DomainError.invalidSocialToken)
        case .cancelled:
            return .failure(DomainError.signInCancelled)
        case .talkUnavailable:
            // 웹 로그인까지 "지원하지 않음"으로 끝난 경우다.
            return .failure(DomainError.providerUnavailable)
        case .failed(let reason):
            Log.warning("카카오 로그인 실패", metadata: ["reason": reason])
            return .failure(DomainError.providerUnavailable)
        }
    }
}
