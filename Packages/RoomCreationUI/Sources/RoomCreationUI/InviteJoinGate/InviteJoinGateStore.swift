import Domain
import MVI

public struct InviteJoinGateState: Equatable, Sendable {
    public var isLoginSheetPresented: Bool
    public var isSigningIn: Bool
    /// 로그인 실패 안내. 시트 위에 띄우고 시트는 닫지 않는다(014-1a).
    public var notice: SignInGateNotice?

    public init() {
        self.isLoginSheetPresented = false
        self.isSigningIn = false
        self.notice = nil
    }
}

public enum InviteJoinGateAction: Equatable, Sendable {
    case start
    case signInChecked(SignInStatus)
    case selectLoginProvider(SocialProvider)
    case dismissLoginSheet
    case signInFinished(SignInResult)
    case dismissNotice
}

public enum InviteJoinGateNav: Equatable, Sendable {
    case proceed
    /// 사용자가 로그인 시트를 닫았다.
    case cancelled
    /// 회원 여부를 확인하지 못했다(네트워크·서버 실패). 시트를 띄우지 않았다.
    case unavailable
}

public typealias InviteJoinGateStore = Store<InviteJoinGateState, InviteJoinGateAction, InviteJoinGateNav>

public func inviteJoinGateReducer(
    gate: SignInGate
) -> (inout InviteJoinGateState, InviteJoinGateAction) -> Effect<InviteJoinGateAction, InviteJoinGateNav> {
    { state, action in
        switch action {
        case .start:
            return .run { send in
                do { send(.signInChecked(try await gate.status())) } catch { return }   // 취소만 던진다
            }

        case .signInChecked(let status):
            switch status {
            case .signedIn: return .navigate(.proceed)
            case .unavailable: return .navigate(.unavailable)
            case .guest:
                state.isLoginSheetPresented = true
                return .none
            }

        // 시트는 열어 둔 채 로그인한다 — 실패하면 그 자리에서 다시 고를 수 있어야 한다(014-1a).
        case .selectLoginProvider(let provider):
            guard state.isLoginSheetPresented, !state.isSigningIn else { return .none }
            state.isSigningIn = true
            state.notice = nil
            return .run { send in
                send(.signInFinished(await gate.signIn(with: provider)))
            }

        case .dismissLoginSheet:
            guard state.isLoginSheetPresented, !state.isSigningIn else { return .none }
            state.isLoginSheetPresented = false
            state.notice = nil
            return .navigate(.cancelled)

        case .signInFinished(let result):
            state.isSigningIn = false
            switch result {
            case .signedIn:
                state.isLoginSheetPresented = false
                return .navigate(.proceed)
            case .cancelled:
                return .none
            case .failed:
                state.notice = .signInFailed
                return .none
            }

        case .dismissNotice:
            state.notice = nil
            return .none
        }
    }
}
