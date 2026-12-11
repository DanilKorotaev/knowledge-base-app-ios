@testable import KnowledgeBaseApp
import XCTest

/// TDD: optimistic user bubble must expose sending → failed delivery state
/// (progress/retry UX on the bubble, not only a detached retry bar).
@MainActor
final class ChatViewModelSendDeliveryStateTests: XCTestCase {
    private func makeSession(id: String) -> KBSession {
        KBSession(id: id, title: "Test", messageCount: 0, updatedAt: nil)
    }

    private func emptyStoreWithSession() -> (InMemoryKBStore, String) {
        let store = InMemoryKBStore(demoSession: false)
        let session = store.createSession(title: "Test")
        return (store, session.id)
    }

    func testSend_marksOptimisticBubbleAsSendingWhileInFlight() async throws {
        let (store, sessionId) = emptyStoreWithSession()
        let client = SlowConnectStreamChatAPIClient(
            store: store,
            connectDelayNanoseconds: 400_000_000
        )
        let viewModel = ChatViewModel(
            session: makeSession(id: sessionId),
            client: client
        )
        viewModel.draft = "hello"

        let sendTask = Task { await viewModel.send() }
        try await Task.sleep(nanoseconds: 50_000_000)

        let optimistic = try XCTUnwrap(viewModel.messages.first)
        XCTAssertTrue(optimistic.id.hasPrefix("kb-optimistic-"))
        XCTAssertEqual(
            viewModel.deliveryState(for: optimistic.id),
            .sending,
            "Optimistic bubble must show sending while upload/stream is in flight"
        )

        await sendTask.value
        XCTAssertNil(
            viewModel.deliveryState(for: optimistic.id),
            "Delivery state clears after successful send replaces optimistic"
        )
    }

    func testSend_onHardFailure_marksOptimisticBubbleAsFailed() async throws {
        let (store, sessionId) = emptyStoreWithSession()
        let client = ChatStreamFailingAPIClient(store: store)
        let viewModel = ChatViewModel(
            session: makeSession(id: sessionId),
            client: client
        )
        viewModel.draft = "fail"

        await viewModel.send()

        let optimistic = try XCTUnwrap(
            viewModel.messages.first { $0.id.hasPrefix("kb-optimistic-") }
        )
        XCTAssertEqual(
            viewModel.deliveryState(for: optimistic.id),
            .failed,
            "Failed send must leave the optimistic bubble in .failed state"
        )
        XCTAssertTrue(viewModel.shouldShowSendRetry(for: optimistic))
        XCTAssertTrue(viewModel.composerDraft.trimmedText.isEmpty)
    }

    func testSend_success_clearsDeliveryStateOnAckedUserMessage() async throws {
        let (store, sessionId) = emptyStoreWithSession()
        let client = StubChatAPIClient(store: store)
        let viewModel = ChatViewModel(
            session: makeSession(id: sessionId),
            client: client
        )
        viewModel.draft = "ok"

        await viewModel.send()

        XCTAssertFalse(viewModel.messages.contains {
            $0.id.hasPrefix("kb-optimistic-")
        })
        for message in viewModel.messages where message.role == .user {
            XCTAssertNil(
                viewModel.deliveryState(for: message.id),
                "Acked/server user messages must not keep a local delivery state"
            )
        }
    }
}
