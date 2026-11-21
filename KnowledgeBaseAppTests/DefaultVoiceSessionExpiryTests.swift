@testable import KnowledgeBaseApp
import XCTest

@MainActor
extension VoiceRoutingContextTests {
    func testRefreshExpiryIfNeeded_noOpWhenStillValid() {
        let store = InMemoryVoiceDefaultStore()
        let routing = VoiceRoutingContext(store: store)
        store.save(
            DefaultVoiceSessionPreference(
                sessionId: "live",
                sessionTitle: "Live",
                expiresAt: Date().addingTimeInterval(3_600),
                previousSessionId: nil,
                previousSessionTitle: nil
            )
        )

        routing.refreshExpiryIfNeeded(now: Date())

        XCTAssertEqual(store.load()?.sessionId, "live")
        XCTAssertNil(routing.defaultExpiredNotice)
    }

    func testValidDefaultPreference_nilWhenExpired() {
        let store = InMemoryVoiceDefaultStore()
        let routing = VoiceRoutingContext(store: store)
        store.save(
            DefaultVoiceSessionPreference(
                sessionId: "expired",
                sessionTitle: "Expired",
                expiresAt: Date().addingTimeInterval(-60),
                previousSessionId: nil,
                previousSessionTitle: nil
            )
        )

        XCTAssertNil(routing.validDefaultPreference)
    }

    func testRefreshExpiryIfNeeded_withoutStoredPreference() {
        let store = InMemoryVoiceDefaultStore()
        let routing = VoiceRoutingContext(store: store)

        routing.refreshExpiryIfNeeded(now: Date())

        XCTAssertNil(store.load())
        XCTAssertNil(routing.defaultExpiredNotice)
    }
}
