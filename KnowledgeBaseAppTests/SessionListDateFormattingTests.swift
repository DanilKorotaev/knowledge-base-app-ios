@testable import KnowledgeBaseApp
import XCTest

final class SessionListDateFormattingTests: XCTestCase {
    func testTodayAndYesterday() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 0))
        let now = Date(timeIntervalSince1970: 1_733_616_000)
        let today = now
        let yesterday = try XCTUnwrap(
            calendar.date(byAdding: .day, value: -1, to: now)
        )
        let older = try XCTUnwrap(
            calendar.date(byAdding: .day, value: -5, to: now)
        )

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
