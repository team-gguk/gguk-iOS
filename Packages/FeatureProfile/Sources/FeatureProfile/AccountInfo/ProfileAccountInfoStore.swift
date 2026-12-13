import DesignSystem
import MVI

public struct ProfileAccountInfoState: Equatable {
    public var account: ProfileAccount
    public var isLogoutDialogPresented: Bool
    public var isSigningOut: Bool

    public init(account: ProfileAccount) {
        self.account = account
        self.isLogoutDialogPresented = false
        self.isSigningOut = false
    }

    public var loginMethods: [MHSocialLoginProvider] { [.kakao, .apple] }

    public func isLinked(_ provider: MHSocialLoginProvider) -> Bool {
        account.linkedProviders.contains(provider)
    }
}

public enum ProfileAccountInfoAction: Equatable {
    case tapBack
    case tapAddLoginMethod
    case tapLogout
    case dismissLogoutDialog
    case confirmLogout
    case signedOut
    case signOutFailed
    case tapWithdraw
}

public enum ProfileAccountInfoNav: Equatable, Sendable {
    case back
    case addLoginMethod
    case withdraw
    case didSignOut
}

public typealias ProfileAccountInfoStore = Store<ProfileAccountInfoState, ProfileAccountInfoAction, ProfileAccountInfoNav>

public func profileAccountInfoReducer(
    accountSession: ProfileAccountSession
) -> (inout ProfileAccountInfoState, ProfileAccountInfoAction) -> Effect<ProfileAccountInfoAction, ProfileAccountInfoNav> {
    { state, action in
        switch action {
        case .tapBack:
            return .navigate(.back)

        case .tapAddLoginMethod:
            return .navigate(.addLoginMethod)

        case .tapWithdraw:
            return .navigate(.withdraw)

        case .tapLogout:
            state.isLogoutDialogPresented = true
            return .none

        case .dismissLogoutDialog:
            state.isLogoutDialogPresented = false
            return .none

        case .confirmLogout:
            guard !state.isSigningOut else { return .none }
            state.isLogoutDialogPresented = false
            state.isSigningOut = true
            return .run { send in
                do {
                    try await accountSession.signOut()
                    send(.signedOut)
                } catch is CancellationError {
                    return
                } catch {
                    send(.signOutFailed)
                }
            }

        case .signedOut:
            state.isSigningOut = false
            return .navigate(.didSignOut)

        case .signOutFailed:
            state.isSigningOut = false
            return .none
        }
    }
}
