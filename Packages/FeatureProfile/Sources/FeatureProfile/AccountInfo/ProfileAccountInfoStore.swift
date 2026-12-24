import Domain
import MVI

public struct ProfileAccountInfoState: Equatable {
    public var account: ProfileAccount
    public var isLogoutDialogPresented: Bool
    public var isSigningOut: Bool
    public var isLinkSheetPresented: Bool
    public var unlinkTarget: SocialProvider?
    public var isUpdatingLink: Bool

    public init(account: ProfileAccount) {
        self.account = account
        self.isLogoutDialogPresented = false
        self.isSigningOut = false
        self.isLinkSheetPresented = false
        self.unlinkTarget = nil
        self.isUpdatingLink = false
    }

    public var loginMethods: [SocialProvider] { [.kakao, .apple] }

    public var linkableProviders: [SocialProvider] {
        loginMethods.filter { !isLinked($0) }
    }

    public var canAddLoginMethod: Bool { !linkableProviders.isEmpty }

    public func isLinked(_ provider: SocialProvider) -> Bool {
        account.linkedProviders.contains(provider)
    }

    /// iOS 에서 쓸 수 있는(loginMethods) 연결 수단이 해제 후에도 하나 남아야 한다.
    /// Google 처럼 iOS 가 제공하지 않는 수단만 남으면 이 기기에서 다시 로그인할 길이 없다.
    public func canUnlink(_ provider: SocialProvider) -> Bool {
        isLinked(provider) && loginMethods.filter(isLinked).count >= 2
    }
}

public enum ProfileAccountInfoAction: Equatable {
    case tapBack
    case tapAddLoginMethod
    case dismissLinkSheet
    case selectLinkProvider(SocialProvider)
    case linked(ProfileAccount)
    case linkCancelled
    case linkFailed(DomainError)
    case tapUnlink(SocialProvider)
    case dismissUnlinkDialog
    case confirmUnlink
    case unlinked(ProfileAccount)
    case unlinkFailed(DomainError)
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
    link: LinkIdentityUseCase,
    unlink: UnlinkIdentityUseCase,
    signOut: SignOutUseCase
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
                    send(.linked(ProfileAccount(linkedProviders: try await link.execute(provider: provider).linkedProviders)))
                } catch is CancellationError {
                    return
                } catch DomainError.signInCancelled {
                    send(.linkCancelled)
                } catch {
                    send(.linkFailed(error as? DomainError ?? .unknown))
                }
            }

        case .linked(let account):
            state.isUpdatingLink = false
            state.isLinkSheetPresented = false
            state.account = account
            return .navigate(.accountChanged(account))

        case .linkCancelled, .linkFailed:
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
                    send(.unlinked(ProfileAccount(linkedProviders: try await unlink.execute(provider: provider).linkedProviders)))
                } catch is CancellationError {
                    return
                } catch {
                    send(.unlinkFailed(error as? DomainError ?? .unknown))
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
                    try await signOut.execute()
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
