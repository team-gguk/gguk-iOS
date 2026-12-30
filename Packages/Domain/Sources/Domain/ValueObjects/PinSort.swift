import Foundation

/// 방 상세·방 리스트의 지도 위 정렬 드롭다운 기준. **선언 순서가 곧 드롭다운 노출 순서**다.
/// 기본값은 ``latest`` 다(기획서 1.1.0 SYS-004 Flow G).
///
/// 홈 덱의 ``PinFilter`` 와 **case 가 달라 재사용하지 않는다** — 홈은 3종(`꾹 Pick`·`최신순`
/// ·`가까운순`)이고 이쪽은 `코멘트순`이 더 있다. 서버도 엔드포인트마다 다른 enum 을 받는다.
///
/// **순위는 서버가 정한다.** 앱은 기준 하나를 지정해 요청하고 받은 순서를 그대로 그린다 —
/// 재정렬하지도, 걸러내지도 않는다. 정렬을 바꿔도 보이는 장소 수는 같다.
///
/// 서버 `sort` 파라미터로 옮기는 매핑은 Data 계층 한 자리(`PinAPI`)에만 있다 — Domain 이 API
/// 스키마를 알지 못하게 한다. 그래서 rawValue 를 두지 않는다(있으면 그게 wire 값인 줄 오인한다).
public enum PinSort: CaseIterable, Equatable, Hashable, Sendable {
    /// 꾹 Pick — 오래 들여다보지 않은 순.
    case recommended
    /// 최신순 — 저장 시각 기준.
    case latest
    /// 거리순 — 내 기준 가까운 순. 좌표가 **필수**다(없이 보내면 서버가 거절한다).
    case distance
    /// 코멘트순 — 코멘트 많은 순.
    case comment

    /// 이 기준이 내 위치를 필요로 하는가. 화면이 좌표를 먼저 받아야 할지 판단하는 데 쓴다.
    public var requiresOrigin: Bool { self == .distance }
}
