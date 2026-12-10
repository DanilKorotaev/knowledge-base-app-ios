@testable import KnowledgeBaseApp
import XCTest

final class ChatRouteTests: XCTestCase {
    func testEqualityDependsOnlyOnNavigationID() {
        let draft = KBSession.makeLocalDraft(title: "A")
        let route = ChatRoute.push(draft)
        let remapped = route.replacingSeed(
            KBSession(
                id: "42",
                title: "A",
                messageCount: 0,
                updatedAt: nil,
                useKnowledgeBase: true
            )
        )

        XCTAssertEqual(route, remapped)
        XCTAssertNotEqual(route.seedSession.id, remapped.seedSession.id)
    }

    func testRemapPromotedDraftKeepsNavigationIDAndPathCount() {
        let draft = KBSession.makeLocalDraft(title: "Voice")
        var path = [ChatRoute.push(draft)]
        let navigationID = path[0].navigationID

        let remapped = ChatNavigationPath.remapPromotedDraft(
            path: &path,
            fromDraftId: draft.id,
            toSessionId: "99"
        )

        XCTAssertTrue(remapped)
        XCTAssertEqual(path.count, 1)
        XCTAssertEqual(path[0].navigationID, navigationID)
        XCTAssertEqual(path[0].seedSession.id, "99")
        XCTAssertEqual(path[0].seedSession.title, "Voice")
    }

    func testRemapPromotedDraftSkipsWhenDraftNotOnPath() {
        var path = [
            ChatRoute.push(
                KBSession(
                    id: "7",
                    title: "Existing",
                    messageCount: 1,
                    updatedAt: nil
                )
            ),
        ]

        let remapped = ChatNavigationPath.remapPromotedDraft(
            path: &path,
            fromDraftId: "draft:missing",
            toSessionId: "99"
        )

        XCTAssertFalse(remapped)
        XCTAssertEqual(path.count, 1)
        XCTAssertEqual(path[0].seedSession.id, "7")
    }

    func testRemapUsesTopmostMatchingDraft() {
        let older = KBSession.makeLocalDraft(title: "Older")
        let newer = KBSession.makeLocalDraft(title: "Newer")
        var path = [ChatRoute.push(older), ChatRoute.push(newer)]

        XCTAssertTrue(
            ChatNavigationPath.remapPromotedDraft(
                path: &path,
                fromDraftId: newer.id,
                toSessionId: "55"
            )
        )
        XCTAssertEqual(path[0].seedSession.id, older.id)
        XCTAssertEqual(path[1].seedSession.id, "55")
    }
}
