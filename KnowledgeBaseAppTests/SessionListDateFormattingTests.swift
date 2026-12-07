@testable import KnowledgeBaseApp
import XCTest

final class SessionListDateFormattingTests: XCTestCase {
    func testTodayAndYesterday() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = Date(timeIntervalSince1970: 1_733_616_000) // 2024-12-08
        let today = now
        let yesterday = calendar.date(
            byAdding: .day,
            value: -1,
            to: now
        )!
        let older = calendar.date(
            byAdding: .day,
            value: -5,
            to: now
        )!

        AppLanguageStore.shared.setOverride(.english)
        XCTAssertEqual(
            SessionListDateFormatting.activityDay(
                today,
                now: now,
                calendar: calendar,
                locale: Locale(identifier: "en_US_POSIX")
            ),
            "Today"
        )
        XCTAssertEqual(
            SessionListDateFormatting.activityDay(
                yesterday,
                now: now,
                calendar: calendar,
                locale: Locale(identifier: "en_US_POSIX")
            ),
            "Yesterday"
        )
        let olderLabel = SessionListDateFormatting.activityDay(
            older,
            now: now,
            calendar: calendar,
            locale: Locale(identifier: "en_US_POSIX")
        )
        XCTAssertFalse(olderLabel == "Today")
        XCTAssertFalse(olderLabel == "Yesterday")
        XCTAssertFalse(olderLabel.isEmpty)
    }
}
