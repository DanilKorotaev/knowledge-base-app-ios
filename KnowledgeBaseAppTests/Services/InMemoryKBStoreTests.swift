@testable import KnowledgeBaseApp
import XCTest

final class InMemoryKBStoreTests: XCTestCase {
    func testDemoSessionByDefault() {
        let store = InMemoryKBStore()
        let sessions = store.sessionsSnapshot()
        XCTAssertEqual(sessions.count, 1)
        XCTAssertEqual(sessions.first?.id, "demo-session")
        XCTAssertEqual(store.messages(for: "demo-session").count, 4)
    }

    func testCreateSessionAndMessages() {
        let store = InMemoryKBStore(demoSession: false)
        let created = store.createSession(title: "  Work  ")
        XCTAssertEqual(created.title, "Work")

        let message
            = KBMessage(id: "m1", role: .user, content: "hi", createdAt: Date())
        store.replaceMessages([message], sessionId: created.id)

        XCTAssertEqual(store.messages(for: created.id).count, 1)
        let sessions = store.sessionsSnapshot()
        XCTAssertEqual(sessions.first?.messageCount, 1)
    }

    func testCreateSessionUsesDefaultTitleWhenEmpty() {
        let store = InMemoryKBStore(demoSession: false)
        let created = store.createSession(title: "   ")
        XCTAssertEqual(created.title, "New session")
    }

    func testDeleteAndRenameSession() {
        let store = InMemoryKBStore(demoSession: true)
        store.updateSessionTitle(id: "demo-session", title: "Renamed")
        XCTAssertEqual(store.sessionsSnapshot().first?.title, "Renamed")
        store.deleteSession(id: "demo-session")
        XCTAssertTrue(store.sessionsSnapshot().isEmpty)
    }
}
