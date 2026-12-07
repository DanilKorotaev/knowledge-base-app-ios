@testable import KnowledgeBaseApp
import XCTest

final class MessageTimestampFormattingTests: XCTestCase {
    func testTodayShowsTimeOnly() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 0))
        let now = Date(timeIntervalSince1970: 1_733_616_000)
        let sameDay = try XCTUnwrap(
            calendar.date(
                bySettingHour: 13,
                minute: 24,
                second: 0,
                of: now
            )
        )
        let label = MessageTimestampFormatting.label(
            for: sameDay,
            now: now,
            calendar: calendar,
            locale: Locale(identifier: "en_US_POSIX")
        )
        XCTAssertEqual(label, "13:24")
    }

    func testOtherDayIncludesDateAndTime() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 0))
        let now = Date(timeIntervalSince1970: 1_733_616_000)
        let earlier = try XCTUnwrap(
            calendar.date(byAdding: .day, value: -5, to: now)
        )
        let stamped = try XCTUnwrap(
            calendar.date(
                bySettingHour: 18,
                minute: 40,
                second: 0,
                of: earlier
            )
        )
        let label = MessageTimestampFormatting.label(
            for: stamped,
            now: now,
            calendar: calendar,
            locale: Locale(identifier: "en_US_POSIX")
        )
        XCTAssertTrue(label.contains("18:40"))
        XCTAssertTrue(label.contains(","))
        XCTAssertFalse(label == "18:40")
    }
}
