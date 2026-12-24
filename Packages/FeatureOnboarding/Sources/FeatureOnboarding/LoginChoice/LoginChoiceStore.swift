import Domain
import MVI

struct LoginChoiceState: Equatable {
    var providers: [SocialProvider] = [.kakao, .apple]
    var signingIn: SocialProvider?
    var isStartingGuest = false
    var hasFailed = false
}

enum LoginChoiceAction: Equatable {
    case tapSignIn(SocialProvider)
    case signedIn(SocialSignInOutcome)
    case signInFailed
    case signInCancelled
    case tapBrowse
    case guestStarted
    case guestStartFailed
    case dismissFailure
}

enum LoginChoiceNav: Equatable, Sendable {
    case didSignInAsNewMember
    case didSignInAsExistingMember
    case didChooseBrowse
}

typealias LoginChoiceStore = Store<LoginChoiceState, LoginChoiceAction, LoginChoiceNav>

func loginChoiceReducer(
    signIn: SocialSignInUseCase,
    startGuest: StartGuestSessionUseCase
) -> (inout LoginChoiceState, LoginChoiceAction) -> Effect<LoginChoiceAction, LoginChoiceNav> {
    { state, action in
        switch action {
        case .tapSignIn(let provider):
            guard state.signingIn == nil, !state.isStartingGuest else { return .none }
            state.signingIn = provider
            state.hasFailed = false
            return .run { send in
                do {
                    send(.signedIn(try await signIn.execute(provider: provider)))
                } catch is CancellationError {
                    return
                } catch DomainError.signInCancelled {
                    send(.signInCancelled)
                } catch {
                    send(.signInFailed)
                }
            }
        case .signedIn(let outcome):
            state.signingIn = nil
            switch outcome {
            case .newMember: return .navigate(.didSignInAsNewMember)
            case .existingMember: return .navigate(.didSignInAsExistingMember)
            }
        case .signInCancelled:
            state.signingIn = nil
            return .none
        case .signInFailed:
            state.signingIn = nil
            state.hasFailed = true
            return .none
        case .tapBrowse:
            guard state.signingIn == nil, !state.isStartingGuest else { return .none }
            state.isStartingGuest = true
            state.hasFailed = false
            return .run { send in
                do {
                    try await startGuest.execute()
                    send(.guestStarted)
                } catch is CancellationError {
                    return
                } catch {
                    send(.guestStartFailed)
                }
            }
        case .guestStarted:
            state.isStartingGuest = false
            return .navigate(.didChooseBrowse)
        case .guestStartFailed:
            state.isStartingGuest = false
            state.hasFailed = true
            return .none
        case .dismissFailure:
            state.hasFailed = false
            return .none
        }
    }
}
