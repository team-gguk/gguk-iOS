import MVI

public struct ProfileWithdrawState: Equatable {
    public var isAgreed: Bool
    public var isConfirmDialogPresented: Bool
    public var isWithdrawing: Bool

    public init() {
        self.isAgreed = false
        self.isConfirmDialogPresented = false
        self.isWithdrawing = false
    }

    public var isWithdrawEnabled: Bool { isAgreed && !isWithdrawing }
}

public enum ProfileWithdrawAction: Equatable {
    case tapBack
    case toggleAgreement
    case tapWithdraw
    case dismissConfirmDialog
    case confirmWithdraw
    case withdrawn
    case withdrawFailed
}

public enum ProfileWithdrawNav: Equatable, Sendable {
    case back
    case didWithdraw
}

public typealias ProfileWithdrawStore = Store<ProfileWithdrawState, ProfileWithdrawAction, ProfileWithdrawNav>

public func profileWithdrawReducer(
    accountSession: ProfileAccountSession
) -> (inout ProfileWithdrawState, ProfileWithdrawAction) -> Effect<ProfileWithdrawAction, ProfileWithdrawNav> {
    { state, action in
        switch action {
        case .tapBack:
            return .navigate(.back)

        case .toggleAgreement:
            guard !state.isWithdrawing else { return .none }
            state.isAgreed.toggle()
            return .none

        case .tapWithdraw:
            guard state.isWithdrawEnabled else { return .none }
            state.isConfirmDialogPresented = true
            return .none

        case .dismissConfirmDialog:
            state.isConfirmDialogPresented = false
            return .none

        case .confirmWithdraw:
            guard state.isWithdrawEnabled else { return .none }
            state.isConfirmDialogPresented = false
            state.isWithdrawing = true
            return .run { send in
                do {
                    try await accountSession.withdraw()
                    send(.withdrawn)
                } catch is CancellationError {
                    return
                } catch {
                    send(.withdrawFailed)
                }
            }

        case .withdrawn:
            state.isWithdrawing = false
            return .navigate(.didWithdraw)

        case .withdrawFailed:
            state.isWithdrawing = false
            return .none
        }
    }
}
