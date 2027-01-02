/// 비회원이 공동방을 만들 때 로그인을 요청하는 시점.
///
/// 위키 2026-12-22 「공동방 로그인은 A안으로 먼저 배포하고 A/B 테스트로 고른다」의 두 안이다.
public enum RoomCreationSignInTiming: Equatable, Sendable {
    /// A안 — "공동방 만들기" 를 누를 때, 방 정보를 입력하기 전.
    case beforeForm
    /// B안 — 방 정보를 다 입력하고 생성할 때.
    case onSubmit
}

/// 지금 사용자에게 적용할 로그인 시점.
///
/// **비회원이 만들기를 눌렀을 때만 부른다** — 두 안이 갈리는 자리가 거기라, 회원이나 화면을 열기만 한
/// 사용자까지 물으면 실험 대상이 아닌 사람이 섞인다. 값을 못 얻으면 구현이 A안으로 답한다.
public protocol RoomCreationSignInTimingUseCase: Sendable {
    func execute() async -> RoomCreationSignInTiming
}

/// 실험 도구가 붙기 전까지 모두에게 A안을 준다.
public struct DefaultRoomCreationSignInTimingUseCase: RoomCreationSignInTimingUseCase {
    public init() {}

    public func execute() async -> RoomCreationSignInTiming { .beforeForm }
}
