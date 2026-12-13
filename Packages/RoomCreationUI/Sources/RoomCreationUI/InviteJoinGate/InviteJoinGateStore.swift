import DesignSystem
import MVI

public struct InviteJoinGateState: Equatable, Sendable {
    public var isLoginSheetPresented: Bool
    public var isSigningIn: Bool

    public init() {
        self.isLoginSheetPresented = false
        self.isSigningIn = false
    }
}

public enum InviteJoinGateAction: Equatable, Sendable {
    case start
    case signInChecked(isSignedIn: Bool)
    case selectLoginProvider(MHSocialLoginProvider)
    case dismissLoginSheet
    case signInFinished(RoomFormSignInResult)
}

public enum InviteJoinGateNav: Equatable, Sendable {
    case proceed
    case cancelled
    case failed
}

public typealias InviteJoinGateStore = Store<InviteJoinGateState, InviteJoinGateAction, InviteJoinGateNav>

public func inviteJoinGateReducer(
    gate: any RoomFormSignInGate
) -> (inout InviteJoinGateState, InviteJoinGateAction) -> Effect<InviteJoinGateAction, InviteJoinGateNav> {
    { state, action in
        switch action {
        case .start:
            return .run { send in
                send(.signInChecked(isSignedIn: await gate.isSignedIn()))
            }

        case .signInChecked(let isSignedIn):
            guard !isSignedIn else { return .navigate(.proceed) }
            state.isLoginSheetPresented = true
            return .none

        case .selectLoginProvider(let provider):
            guard state.isLoginSheetPresented, !state.isSigningIn else { return .none }
            state.isLoginSheetPresented = false
            state.isSigningIn = true
            return .run { send in
                send(.signInFinished(await gate.signIn(with: provider)))
            }

        case .dismissLoginSheet:
            guard state.isLoginSheetPresented else { return .none }
            state.isLoginSheetPresented = false
            return .navigate(.cancelled)

        case .signInFinished(let result):
            state.isSigningIn = false
            switch result {
            case .signedIn: return .navigate(.proceed)
            case .cancelled: return .navigate(.cancelled)
            case .failed: return .navigate(.failed)
            }
        }
    }
}
