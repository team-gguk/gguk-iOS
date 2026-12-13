import Domain
import MVI

struct LoginChoiceState: Equatable {
    var providers: [SocialProvider] = [.kakao, .apple]
    var signingIn: SocialProvider?
    var hasFailed = false
}

enum LoginChoiceAction: Equatable {
    case tapSignIn(SocialProvider)
    case signedIn(SocialSignInOutcome)
    case signInFailed
    case signInCancelled
    case tapBrowse
}

enum LoginChoiceNav: Equatable, Sendable {
    case didSignInAsNewMember
    case didSignInAsExistingMember
    case didChooseBrowse
}

typealias LoginChoiceStore = Store<LoginChoiceState, LoginChoiceAction, LoginChoiceNav>

func loginChoiceReducer(signIn: SocialSignInUseCase) -> (inout LoginChoiceState, LoginChoiceAction) -> Effect<LoginChoiceAction, LoginChoiceNav> {
    { state, action in
        switch action {
        case .tapSignIn(let provider):
            guard state.signingIn == nil else { return .none }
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
            guard state.signingIn == nil else { return .none }
            state.hasFailed = false
            return .navigate(.didChooseBrowse)
        }
    }
}
