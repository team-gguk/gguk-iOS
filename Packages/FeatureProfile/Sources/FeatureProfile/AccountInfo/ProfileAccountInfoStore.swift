import DesignSystem
import MVI

public struct ProfileAccountInfoState: Equatable {
    public var account: ProfileAccount
    public var isLogoutDialogPresented: Bool
    public var isSigningOut: Bool
    public var isLinkSheetPresented: Bool
    public var unlinkTarget: MHSocialLoginProvider?
    public var isUpdatingLink: Bool

    public init(account: ProfileAccount) {
        self.account = account
        self.isLogoutDialogPresented = false
        self.isSigningOut = false
        self.isLinkSheetPresented = false
        self.unlinkTarget = nil
        self.isUpdatingLink = false
    }

    public var loginMethods: [MHSocialLoginProvider] { [.kakao, .apple] }

    public var linkableProviders: [MHSocialLoginProvider] {
        loginMethods.filter { !isLinked($0) }
    }

    public var canAddLoginMethod: Bool { !linkableProviders.isEmpty }

    public func isLinked(_ provider: MHSocialLoginProvider) -> Bool {
        account.linkedProviders.contains(provider)
    }

    public func canUnlink(_ provider: MHSocialLoginProvider) -> Bool {
        isLinked(provider) && account.linkedProviders.count > 1
    }
}

public enum ProfileAccountInfoAction: Equatable {
    case tapBack
    case tapAddLoginMethod
    case dismissLinkSheet
    case selectLinkProvider(MHSocialLoginProvider)
    case linked(ProfileAccount)
    case linkFailed
    case tapUnlink(MHSocialLoginProvider)
    case dismissUnlinkDialog
    case confirmUnlink
    case unlinked(ProfileAccount)
    case unlinkFailed
    case tapLogout
    case dismissLogoutDialog
    case confirmLogout
    case signedOut
    case signOutFailed
    case tapWithdraw
}

public enum ProfileAccountInfoNav: Equatable, Sendable {
    case back
    case accountChanged(ProfileAccount)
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
            guard state.canAddLoginMethod else { return .none }
            state.isLinkSheetPresented = true
            return .none

        case .dismissLinkSheet:
            state.isLinkSheetPresented = false
            return .none

        case .selectLinkProvider(let provider):
            guard !state.isUpdatingLink, state.linkableProviders.contains(provider) else { return .none }
            state.isUpdatingLink = true
            return .run { send in
                do {
                    send(.linked(try await accountSession.link(provider)))
                } catch is CancellationError {
                    return
                } catch {
                    send(.linkFailed)
                }
            }

        case .linked(let account):
            state.isUpdatingLink = false
            state.isLinkSheetPresented = false
            state.account = account
            return .navigate(.accountChanged(account))

        case .linkFailed:
            state.isUpdatingLink = false
            return .none

        case .tapUnlink(let provider):
            guard state.canUnlink(provider) else { return .none }
            state.unlinkTarget = provider
            return .none

        case .dismissUnlinkDialog:
            state.unlinkTarget = nil
            return .none

        case .confirmUnlink:
            guard let provider = state.unlinkTarget else { return .none }
            state.unlinkTarget = nil
            guard !state.isUpdatingLink, state.canUnlink(provider) else { return .none }
            state.isUpdatingLink = true
            return .run { send in
                do {
                    send(.unlinked(try await accountSession.unlink(provider)))
                } catch is CancellationError {
                    return
                } catch {
                    send(.unlinkFailed)
                }
            }

        case .unlinked(let account):
            state.isUpdatingLink = false
            state.account = account
            return .navigate(.accountChanged(account))

        case .unlinkFailed:
            state.isUpdatingLink = false
            return .none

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
