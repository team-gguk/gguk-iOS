import Foundation
import Testing
@testable import Core

struct ElapsedTimeTextTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)   // 2027-01-15 17:00 KST
    private let seoul = TimeZone(identifier: "Asia/Seoul")!

    private static let minute: TimeInterval = 60
    private static let hour: TimeInterval = 3600
    private static let day: TimeInterval = 86_400
    private static let week: TimeInterval = 7 * day

    private static let cases: [(elapsed: TimeInterval, expected: String)] = [
        (-hour, "방금"),   // 시계가 어긋난 미래
        (0, "방금"),
        (hour - minute, "방금"),
        (hour, "1시간 전"),
        (day - minute, "23시간 전"),
        (day, "1일 전"),
        (week - hour, "6일 전"),
        (week, "2027년 01월 08일"),
        (30 * day, "2026년 12월 16일"),
    ]

    @Test("구간 경계", arguments: cases)
    func boundaries(elapsed: TimeInterval, expected: String) {
        #expect(ElapsedTimeText.text(since: now.addingTimeInterval(-elapsed), now: now, timeZone: seoul) == expected)
    }

    @Test("날짜가 바뀌어도 1시간이 안 됐으면 방금이다")
    func crossingMidnight() {
        let midnight = Date(timeIntervalSince1970: 1_799_938_800)   // 2027-01-15 00:00 KST
        #expect(ElapsedTimeText.text(
            since: midnight.addingTimeInterval(-60), now: midnight.addingTimeInterval(60), timeZone: seoul
        ) == "방금")
    }

    @Test("날짜는 넘겨받은 시간대로 적는다")
    func usesTimeZone() {
        let utc = TimeZone(identifier: "UTC")!
        let date = Date(timeIntervalSince1970: 1_798_734_600)   // 2026-12-31 16:30 UTC = 2027-01-01 01:30 KST
        #expect(ElapsedTimeText.text(since: date, now: now, timeZone: seoul) == "2027년 01월 01일")
        #expect(ElapsedTimeText.text(since: date, now: now, timeZone: utc) == "2026년 12월 31일")
    }
}
