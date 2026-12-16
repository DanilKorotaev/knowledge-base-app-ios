@testable import KnowledgeBaseApp
import XCTest

final class YandexDiskPathTests: XCTestCase {
    func testParentOfNestedFolder() {
        XCTAssertEqual(YandexDiskPath.parent(of: "/notes/docs"), "/notes")
    }

    func testParentOfRootChildIsRoot() {
        XCTAssertEqual(YandexDiskPath.parent(of: "/photos"), "/")
    }

    func testParentOfRootStaysRoot() {
        XCTAssertEqual(YandexDiskPath.parent(of: "/"), "/")
    }

    func testCallbackReadsYandexQuery() throws {
        let url = try XCTUnwrap(
            URL(string: "https://kbapp.staging.coredan.ru/app/?yandex=connected")
        )
        XCTAssertEqual(YandexOAuthCallback.result(from: url), "connected")
    }

    func testCallbackWithoutQueryIsError() throws {
        let url = try XCTUnwrap(
            URL(string: "https://kbapp.staging.coredan.ru/app/")
        )
        XCTAssertEqual(YandexOAuthCallback.result(from: url), "error")
    }

    func testMissingCallbackIsError() {
        XCTAssertEqual(YandexOAuthCallback.result(from: nil), "error")
    }
}
