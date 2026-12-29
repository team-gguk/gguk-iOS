import Domain
import MVI

/// 공동방 만들기 게이트가 쓰는 의존. 만들기 진입점을 가진 Feature 의 deps 가 이 프로토콜을 확장한다.
public protocol RoomCreationGateDeps {
    var fetchProfile: FetchProfileUseCase { get }
    var signIn: SocialSignInUseCase { get }
    var roomCreationSignInTiming: RoomCreationSignInTimingUseCase { get }
}

/// 만들기 폼이 로그인을 어떻게 다룰지. 게이트가 정하고, 화면 이동에 실려 폼까지 간다.
public enum RoomFormSignIn: Hashable, Sendable {
    /// 이미 회원이다.
    case notNeeded
    /// 생성 직전에 로그인을 요청한다(B안 비회원).
    case required
    /// 폼에 오기 직전에 로그인했다(A안 비회원). 폼이 완료 안내를 띄운다.
    case completed(SocialProvider)
}

/// "공동방 만들기" 를 누른 사용자를 어디로 보낼지에 대한 답.
public enum RoomCreationEntry: Equatable, Sendable {
    /// 입력 폼을 연다.
    case openForm(signIn: RoomFormSignIn)
    /// 폼을 열기 전에 로그인을 요청한다(A안 비회원).
    case requestSignIn
    /// 회원 여부를 확인하지 못했다. 시트 없이 오류만 알린다.
    case unavailable
}

/// 공동방 만들기의 회원 확인 + 로그인 시점 결정 + 소셜 로그인.
public struct RoomCreationGate: Sendable {
    private let signInGate: SignInGate
    private let timing: RoomCreationSignInTimingUseCase

    public init(signInGate: SignInGate, timing: RoomCreationSignInTimingUseCase) {
        self.signInGate = signInGate
        self.timing = timing
    }

    public init(deps: RoomCreationGateDeps) {
        self.init(
            signInGate: SignInGate(fetchProfile: deps.fetchProfile, signIn: deps.signIn),
            timing: deps.roomCreationSignInTiming
        )
    }

    /// 취소(`CancellationError`)는 결과가 아니므로 그대로 던진다.
    func entry() async throws -> RoomCreationEntry {
        switch try await signInGate.status() {
        case .signedIn: return .openForm(signIn: .notNeeded)
        case .unavailable: return .unavailable
        // 시점은 비회원으로 확인된 뒤에만 묻는다(``RoomCreationSignInTimingUseCase``).
        case .guest:
            switch await timing.execute() {
            case .beforeForm: return .requestSignIn
            case .onSubmit: return .openForm(signIn: .required)
            }
        }
    }

    func signIn(with provider: SocialProvider) async -> SignInResult {
        await signInGate.signIn(with: provider)
    }
}

/// 게이트를 쓰는 화면의 State 가 품는 조각.
public struct RoomCreationGateState: Equatable, Sendable {
    /// 회원 여부를 확인하는 중. 조회가 네트워크라 연타하면 만들기 화면이 두 번 열린다.
    public var isChecking = false
    public var isLoginSheetPresented = false
    /// 소셜 로그인 진행 중. 시트는 연 채로 두고 중복 탭·닫기를 막는다.
    public var isSigningIn = false
    /// 로그인 실패는 시트 위에, 확인 불가(네트워크)는 화면에 띄운다.
    public var notice: SignInGateNotice?

    public init() {}
}

public enum RoomCreationGateAction: Equatable, Sendable {
    /// "공동방 만들기" 를 눌렀다 — 회원 확인을 시작한다.
    case check
    case checked(RoomCreationEntry)
    case selectLoginProvider(SocialProvider)
    /// 로그인 시트를 닫았다("나중에 할게요"·스와이프).
    case dismissLoginSheet
    case signInFinished(SocialProvider, SignInResult)
    /// 안내를 거둔다 — 화면이 잠깐 띄웠다 스스로 부른다.
    case dismissNotice
}

public extension RoomCreationGate {
    /// 화면의 reduce 가 게이트 액션을 넘기는 곳. 지난 뒤 할 일(화면 열기·저장)만 화면이 `onPassed` 로 정한다.
    ///
    /// `onPassed` 는 화면 State 전체를 받는다 — 게이트 조각을 고치는 중에는 화면이 자기 State 를 함께 고칠 수 없다.
    func reduce<State, Action, Nav>(
        _ state: inout State,
        at gateState: WritableKeyPath<State, RoomCreationGateState>,
        _ action: RoomCreationGateAction,
        embed: @escaping @Sendable (RoomCreationGateAction) -> Action,
        onPassed: (inout State, RoomFormSignIn) -> Effect<Action, Nav>
    ) -> Effect<Action, Nav> {
        let outcome: RoomCreationGateOutcome<Action, Nav> = state[keyPath: gateState].reduce(action, gate: self, embed: embed)
        switch outcome {
        case .pending(let effect): return effect
        case .passed(let signIn): return onPassed(&state, signIn)
        }
    }
}

private enum RoomCreationGateOutcome<Action, Nav> {
    /// 아직 게이트 안이다.
    case pending(Effect<Action, Nav>)
    /// 게이트를 지났다.
    case passed(signIn: RoomFormSignIn)
}

private extension RoomCreationGateState {
    mutating func reduce<Action, Nav>(
        _ action: RoomCreationGateAction,
        gate: RoomCreationGate,
        embed: @escaping @Sendable (RoomCreationGateAction) -> Action
    ) -> RoomCreationGateOutcome<Action, Nav> {
        switch action {
        case .check:
            guard !isChecking, !isLoginSheetPresented else { return .pending(.none) }
            isChecking = true
            notice = nil
            return .pending(.run { send in
                do { send(embed(.checked(try await gate.entry()))) } catch { return }   // 취소만 던진다
            })
        case .checked(let entry):
            isChecking = false
            switch entry {
            case .openForm(let signIn):
                return .passed(signIn: signIn)
            case .requestSignIn:
                isLoginSheetPresented = true
            // 확인하지 못했는데 비회원으로 치면 회원에게 로그인 시트가 뜬다.
            case .unavailable:
                notice = .networkUnavailable
            }
            return .pending(.none)
        // 시트는 연 채로 로그인한다 — 실패하면 그 자리에서 다시 고를 수 있어야 한다(014-1a).
        case .selectLoginProvider(let provider):
            guard isLoginSheetPresented, !isSigningIn else { return .pending(.none) }
            isSigningIn = true
            notice = nil
            return .pending(.run { send in
                send(embed(.signInFinished(provider, await gate.signIn(with: provider))))
            })
        case .dismissLoginSheet:
            guard isLoginSheetPresented, !isSigningIn else { return .pending(.none) }
            isLoginSheetPresented = false
            notice = nil
            return .pending(.none)
        case .signInFinished(let provider, let result):
            isSigningIn = false
            switch result {
            case .signedIn:
                isLoginSheetPresented = false
                return .passed(signIn: .completed(provider))
            case .cancelled:
                break
            case .failed:
                notice = .signInFailed
            }
            return .pending(.none)
        case .dismissNotice:
            notice = nil
            return .pending(.none)
        }
    }
}
