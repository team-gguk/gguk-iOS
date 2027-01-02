import Domain
import MVI

/// 공동방 만들기 게이트가 쓰는 의존. 만들기 진입점을 가진 Feature 의 deps 가 이 프로토콜을 확장한다.
public protocol RoomCreationGateDeps {
    var fetchProfile: FetchProfileUseCase { get }
    var signIn: SocialSignInUseCase { get }
    var lastKnownProfile: LastKnownProfileUseCase { get }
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
///
/// 비회원이 **예전에 참여한 공동방**을 눌렀을 때의 로그인(위키 SYS-016)도 여기서 맡는다 — 로그인 시트와
/// 진행 상태를 만들기와 나눠 쓴다. 이쪽은 만들기의 로그인 시점(A/B안)과 무관하게 언제나 먼저 로그인한다.
public struct RoomCreationGate: Sendable {
    private let signInGate: SignInGate
    private let timing: RoomCreationSignInTimingUseCase
    private let lastKnownProfile: LastKnownProfileUseCase

    public init(
        signInGate: SignInGate,
        timing: RoomCreationSignInTimingUseCase,
        lastKnownProfile: LastKnownProfileUseCase
    ) {
        self.signInGate = signInGate
        self.timing = timing
        self.lastKnownProfile = lastKnownProfile
    }

    public init(deps: RoomCreationGateDeps) {
        self.init(
            signInGate: SignInGate(fetchProfile: deps.fetchProfile, signIn: deps.signIn),
            timing: deps.roomCreationSignInTiming,
            lastKnownProfile: deps.lastKnownProfile
        )
    }

    /// 공동방 내용이 잠겨 있는가 — 서버는 비회원에게 공동방을 목록으로만 보여 주고 내용은 403 으로 막는다.
    ///
    /// 서버에 묻지 않고 마지막으로 읽은 프로필로 답한다. 회원이 방을 누를 때마다 조회를 기다리게 하지
    /// 않으려는 것이고, 값이 낡았더라도 방을 누르면 그때 서버에 다시 확인한다(`.checkSharedRoom`).
    private func isSharedRoomLocked() -> Bool {
        lastKnownProfile.execute()?.isGuest ?? false
    }

    /// 화면이 들고 있는 잠금 여부가 낡았으면 고칠 액션을 준다. 화면은 방 목록을 받을 때마다 부른다.
    public func sharedRoomLockChange(from wasLocked: Bool) -> RoomCreationGateAction? {
        let isLocked = isSharedRoomLocked()
        return isLocked == wasLocked ? nil : .sharedRoomLockChanged(isLocked)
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

    func status() async throws -> SignInStatus {
        try await signInGate.status()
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
    /// 공동방 내용이 잠겨 있는가(``RoomCreationGate/sharedRoomLockChange(from:)``). 참이면 공동방을 누를 때 로그인을 거친다.
    public var isSharedRoomLocked = false
    /// 로그인을 부른 예전 공동방. `nil` 이면 만들기가 부른 것이다.
    /// 시트가 닫히는 동안 문구가 바뀌지 않도록 닫을 때가 아니라 다음 확인을 시작할 때 갈아 끼운다.
    public var requestedRoomID: String?

    public init() {}

    /// 진행 중인 회원 확인의 결과를 버린다 — 확인을 부른 화면(시트)이 먼저 닫혔을 때 쓴다.
    public mutating func discardSharedRoomCheck() {
        guard requestedRoomID != nil else { return }
        isChecking = false
    }
}

public enum RoomCreationGateAction: Equatable, Sendable {
    /// "공동방 만들기" 를 눌렀다 — 회원 확인을 시작한다.
    case check
    case checked(RoomCreationEntry)
    /// 공동방 잠금 여부가 바뀌었다. 화면이 방 목록을 받을 때 함께 보낸다.
    case sharedRoomLockChanged(Bool)
    /// 잠긴 공동방을 눌렀다 — 회원인지 다시 확인하고, 비회원이면 로그인을 요청한다.
    case checkSharedRoom(String)
    case sharedRoomChecked(String, SignInStatus)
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
    /// 예전 공동방이 부른 로그인은 `onSharedRoomUnlocked` 로 끝난다(누른 방의 id 를 준다).
    /// 계정 기록이 옮겨진 뒤라 화면은 들고 있던 방 목록을 다시 받아야 한다.
    ///
    /// `onPassed` 는 화면 State 전체를 받는다 — 게이트 조각을 고치는 중에는 화면이 자기 State 를 함께 고칠 수 없다.
    func reduce<State, Action, Nav>(
        _ state: inout State,
        at gateState: WritableKeyPath<State, RoomCreationGateState>,
        _ action: RoomCreationGateAction,
        embed: @escaping @Sendable (RoomCreationGateAction) -> Action,
        onSharedRoomUnlocked: (inout State, String) -> Effect<Action, Nav> = { _, _ in .none },
        onPassed: (inout State, RoomFormSignIn) -> Effect<Action, Nav>
    ) -> Effect<Action, Nav> {
        let outcome: RoomCreationGateOutcome<Action, Nav> = state[keyPath: gateState].reduce(action, gate: self, embed: embed)
        switch outcome {
        case .pending(let effect): return effect
        case .passed(let signIn): return onPassed(&state, signIn)
        case .sharedRoomUnlocked(let roomID): return onSharedRoomUnlocked(&state, roomID)
        }
    }
}

private enum RoomCreationGateOutcome<Action, Nav> {
    /// 아직 게이트 안이다.
    case pending(Effect<Action, Nav>)
    /// 게이트를 지났다.
    case passed(signIn: RoomFormSignIn)
    /// 회원이 되어 예전 공동방을 쓸 수 있다.
    case sharedRoomUnlocked(roomID: String)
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
            requestedRoomID = nil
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
        case .sharedRoomLockChanged(let isLocked):
            isSharedRoomLocked = isLocked
            return .pending(.none)
        case .checkSharedRoom(let roomID):
            guard !isChecking, !isLoginSheetPresented else { return .pending(.none) }
            isChecking = true
            notice = nil
            requestedRoomID = roomID
            return .pending(.run { send in
                do { send(embed(.sharedRoomChecked(roomID, try await gate.status()))) } catch { return }   // 취소만 던진다
            })
        case .sharedRoomChecked(let roomID, let status):
            // 확인하는 사이 부른 화면이 닫혔다(``RoomCreationGateState/discardSharedRoomCheck()``).
            guard isChecking, requestedRoomID == roomID else { return .pending(.none) }
            isChecking = false
            switch status {
            // 다른 화면에서 이미 로그인했다 — 들고 있던 잠금이 낡은 것이다.
            case .signedIn:
                isSharedRoomLocked = false
                return .sharedRoomUnlocked(roomID: roomID)
            case .guest:
                isLoginSheetPresented = true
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
                isSharedRoomLocked = false
                if let requestedRoomID { return .sharedRoomUnlocked(roomID: requestedRoomID) }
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
