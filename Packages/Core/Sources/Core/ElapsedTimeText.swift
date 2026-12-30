import Foundation

/// 지난 시각을 화면에 적는 문구. 코멘트 작성 시각과 알림 수신 시각이 같은 구간을 쓴다
/// (기획서 1.1.0 「시간 표시」).
///
/// 1시간 미만 `방금` / 24시간 미만 `N시간 전` / 7일 미만 `N일 전` / 그 이상 `2027년 01월 01일`.
/// 날짜가 바뀌었는지가 아니라 **흐른 시간**으로 가른다.
public enum ElapsedTimeText {
    private static let hour: TimeInterval = 3600
    private static let day: TimeInterval = 24 * hour
    private static let week: TimeInterval = 7 * day

    public static func text(since date: Date, now: Date, timeZone: TimeZone = .current) -> String {
        let elapsed = now.timeIntervalSince(date)   // 시계가 어긋나 음수여도 "방금" 으로 흡수된다
        if elapsed < hour { return "방금" }
        if elapsed < day { return "\(Int(elapsed / hour))시간 전" }
        if elapsed < week { return "\(Int(elapsed / day))일 전" }

        // 기기 달력이 불교력·일본력이면 연도가 다르게 나와 그레고리력으로 고정한다.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d년 %02d월 %02d일", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}
