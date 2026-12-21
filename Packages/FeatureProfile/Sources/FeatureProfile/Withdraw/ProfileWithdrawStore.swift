import Domain
import MVI

public struct ProfileWithdrawState: Equatable {
    public var isAgreed: Bool
    public var isWithdrawing: Bool

    public init() {
        self.isAgreed = false
        self.isWithdrawing = false
    }

    public var isWithdrawEnabled: Bool { isAgreed && !isWithdrawing }
}

public enum ProfileWithdrawAction: Equatable {
    case tapBack
    case toggleAgreement
    case tapWithdraw
    case withdrawn
    case withdrawFailed
}

public enum ProfileWithdrawNav: Equatable, Sendable {
    case back
    case didWithdraw
}

public typealias ProfileWithdrawStore = Store<ProfileWithdrawState, ProfileWithdrawAction, ProfileWithdrawNav>

public func profileWithdrawReducer(
    withdraw: WithdrawUseCase
) -> (inout ProfileWithdrawState, ProfileWithdrawAction) -> Effect<ProfileWithdrawAction, ProfileWithdrawNav> {
    { state, action in
        switch action {
        case .tapBack:
            return .navigate(.back)

        case .toggleAgreement:
            guard !state.isWithdrawing else { return .none }
            state.isAgreed.toggle()
            return .none

        // 안내 화면 자체가 한 번의 확인이다 — 동의 후 탈퇴하기를 누르면 바로 탈퇴한다(별도 확인창 없음).
        case .tapWithdraw:
            guard state.isWithdrawEnabled else { return .none }
            state.isWithdrawing = true
            return .run { send in
                do {
                    try await withdraw.execute()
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
