@testable import KnowledgeBaseApp
import XCTest

@MainActor
final class ChatViewModelTests: XCTestCase {
    func makeSession(id: String = "test-session") -> KBSession {
        KBSession(id: id, title: "Test", messageCount: 0, updatedAt: nil)
    }

    func emptyStoreWithSession() -> (InMemoryKBStore, String) {
        let store = InMemoryKBStore(demoSession: false)
        let session = store.createSession(title: "Test")
        return (store, session.id)
    }

    func testSend_setsWaitingImmediatelyAfterOptimisticAppend() async throws {
        let (store, sessionId) = emptyStoreWithSession()
        let client = SlowConnectStreamChatAPIClient(
            store: store,
            connectDelayNanoseconds: 500_000_000
        )
        let viewModel
            = ChatViewModel(session: makeSession(id: sessionId), client: client)
        viewModel.draft = "hello"

        let sendTask = Task { await viewModel.send() }
        try await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertEqual(viewModel.assistantReplyPhase, .waiting)
        XCTAssertEqual(viewModel.messages.count, 1)
        await sendTask.value
        XCTAssertEqual(viewModel.assistantReplyPhase, .idle)
    }

    func testSend_setsWaitingBeforeFirstStreamChunk() async throws {
        let (store, sessionId) = emptyStoreWithSession()
        var client = StubChatAPIClient(store: store)
        client.streamInitialDelayNanoseconds = 300_000_000

        let viewModel
            = ChatViewModel(session: makeSession(id: sessionId), client: client)
        viewModel.draft = "hello"

        let sendTask = Task { await viewModel.send() }
        try await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertEqual(viewModel.assistantReplyPhase, .waiting)
        await sendTask.value
        XCTAssertEqual(viewModel.assistantReplyPhase, .idle)
        XCTAssertFalse(viewModel.messages.isEmpty)
    }

    func testSend_transitionsThroughStreamingToIdle() async throws {
        let (store, sessionId) = emptyStoreWithSession()
        let client = StubChatAPIClient(store: store)
        let viewModel
            = ChatViewModel(session: makeSession(id: sessionId), client: client)
        viewModel.draft = "ping"

        await viewModel.send()

        XCTAssertEqual(viewModel.assistantReplyPhase, .idle)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertTrue(viewModel.messages.contains {
            $0.role == .user && $0.content == "ping"
        })
        XCTAssertTrue(viewModel.messages.contains { $0.role == .assistant })
    }

    func testStructuredUIFlow_startAndConfirmYes() async {
        let (store, sessionId) = emptyStoreWithSession()
        let client = StubChatAPIClient(store: store)
        let viewModel
            = ChatViewModel(session: makeSession(id: sessionId), client: client)

        await viewModel.startStructuredUIFlow()
        XCTAssertFalse(viewModel.isSendingUIEvent)
        XCTAssertNil(viewModel.errorMessage)
        let welcome = viewModel.messages.last { $0.role == .assistant }
        XCTAssertEqual(
            welcome?.structuredUI?.screen.supportedChildren
                .first { $0.type == "button" }?.label,
            "Yes"
        )

        await viewModel.sendStructuredUIEvent(
            actionId: "confirm_yes",
            componentId: "btn_yes"
        )
        XCTAssertTrue(viewModel.messages.contains {
            $0.role == .user && $0.content == "[UI] Yes"
        })
        let confirmed = viewModel.messages.last { $0.role == .assistant }
        XCTAssertEqual(
            confirmed?.structuredUI?.screen.supportedChildren
                .first { $0.type == "text" }?.text,
            "Confirmed"
        )
    }

    func testActiveStructuredUIMessageId_isLatestAssistantPanel() {
        let viewModel = ChatViewModel(
            session: makeSession(),
            client:
                StubChatAPIClient(store: InMemoryKBStore(demoSession: false))
        )
        let older = KBMessage(
            id: "1",
            role: .assistant,
            content: "old",
            createdAt: Date(),
            structuredUI: KBStructuredUIDocument(
                schemaVersion: 1,
                screen: KBStructuredUINode(
                    type: "vstack",
                    id: "root",
                    text: nil,
                    label: nil,
                    actionId: nil,
                    children: []
                )
            )
        )
        let newer = KBMessage(
            id: "2",
            role: .assistant,
            content: "new",
            createdAt: Date(),
            structuredUI: KBStructuredUIDocument(
                schemaVersion: 1,
                screen: KBStructuredUINode(
                    type: "vstack",
                    id: "root2",
                    text: nil,
                    label: nil,
                    actionId: nil,
                    children: []
                )
            )
        )
        viewModel.messages = [older, newer]
        viewModel.structuredUIPreferenceEnabled = true
        XCTAssertEqual(viewModel.activeStructuredUIMessageId, "2")
    }

    func testDismissStructuredUIFlow_turnsModeOffWithoutUserStub() async {
        let (store, sessionId) = emptyStoreWithSession()
        let client = StubChatAPIClient(store: store)
        let viewModel
            = ChatViewModel(session: makeSession(id: sessionId), client: client)
        viewModel.structuredUIPreferenceEnabled = true

        await viewModel.startStructuredUIFlow()
        XCTAssertNotNil(viewModel.activeStructuredUIMessageId)

        await viewModel.dismissStructuredUIFlow()
        XCTAssertFalse(
            viewModel.messages
                .contains { $0.role == .user && $0.content.hasPrefix("[UI]") }
        )
        XCTAssertEqual(viewModel.messages.last?.content, "Interactive "
            + "UI closed.")
    }

    func testToggleStructuredUIPreference_persists() {
        let previous = StructuredUIPreference.isEnabled
        defer { StructuredUIPreference.isEnabled = previous }

        let viewModel = ChatViewModel(
            session: makeSession(),
            client:
                StubChatAPIClient(store: InMemoryKBStore(demoSession: false))
        )
        viewModel.structuredUIPreferenceEnabled = true
        viewModel.toggleStructuredUIPreference()
        XCTAssertFalse(viewModel.structuredUIPreferenceEnabled)
        XCTAssertFalse(StructuredUIPreference.isEnabled)
        viewModel.toggleStructuredUIPreference()
        XCTAssertTrue(viewModel.structuredUIPreferenceEnabled)
    }

    func testSend_onError_keepsOptimisticOffersRetryWithoutRestoringComposer()
        async throws {
        let (store, sessionId) = emptyStoreWithSession()
        let client = ChatStreamFailingAPIClient(store: store)
        let viewModel
            = ChatViewModel(session: makeSession(id: sessionId), client: client)
        viewModel.draft = "fail"

        await viewModel.send()

        XCTAssertEqual(viewModel.assistantReplyPhase, .idle)
        XCTAssertTrue(viewModel.composerDraft.trimmedText.isEmpty)
        XCTAssertEqual(viewModel.messages.count, 1)
        XCTAssertEqual(viewModel.messages.first?.role, .user)
        XCTAssertEqual(viewModel.messages.first?.content, "fail")
        XCTAssertNotNil(viewModel.pendingSendRetry)
        XCTAssertEqual(
            viewModel.pendingSendRetry?.anchorMessageId,
            viewModel.messages.first?.id
        )
    }

    func testSend_onError_assistantInFeed_clearsComposerAndOffersRetry()
        async throws {
        let (store, sessionId) = emptyStoreWithSession()
        let user = KBMessage(
            id: "u1",
            role: .user,
            content: "fail",
            createdAt: Date()
        )
        let assistant = KBMessage(
            id: "a1",
            role: .assistant,
            content: "❌ Произошла ошибка. Попробуйте "
                + "позже или обратитесь к администратору.",
            createdAt: Date()
        )
        store.replaceMessages([user, assistant], sessionId: sessionId)

        let client = ChatStreamFailingAPIClient(store: store)
        let viewModel
            = ChatViewModel(session: makeSession(id: sessionId), client: client)
        viewModel.draft = "fail"

        await viewModel.send()

        XCTAssertTrue(viewModel.composerDraft.trimmedText.isEmpty)
        XCTAssertEqual(viewModel.messages.last?.role, .assistant)
        XCTAssertFalse(viewModel.messages.contains {
            $0.id.hasPrefix("kb-optimistic-")
        })
        XCTAssertNotNil(viewModel.pendingSendRetry)
        if case .text(let text) = viewModel.pendingSendRetry?.kind {
            XCTAssertEqual(text, "fail")
        } else {
            XCTFail("Expected text retry for pipeline error")
        }
    }
}

extension ChatViewModelTests {
    func testApplyExternalAssistantPhase_scrollsToBottomWhenActive() {
        let store = InMemoryKBStore()
        let client = StubChatAPIClient(store: store)
        let viewModel = ChatViewModel(session: makeSession(), client: client)

        viewModel.applyExternalAssistantPhase(.waiting)
        XCTAssertEqual(viewModel.assistantReplyPhase, .waiting)
        XCTAssertEqual(viewModel.scrollIntent, .scrollToBottom)

        viewModel.acknowledgeScrollIntent()
        viewModel.applyExternalAssistantPhase(.streaming(text: "voice"))
        XCTAssertEqual(viewModel.scrollIntent, .scrollToBottom)
    }

    func testReloadLatestWindow_clearsAssistantPhase() async throws {
        let (store, sessionId) = emptyStoreWithSession()
        let client = StubChatAPIClient(store: store)
        let viewModel
            = ChatViewModel(session: makeSession(id: sessionId), client: client)
        viewModel.assistantReplyPhase = .finalizing(text: "partial")

        await viewModel.reloadLatestWindow()

        XCTAssertEqual(viewModel.assistantReplyPhase, .idle)
    }

    func testLoad_populatesInitialWindow() async throws {
        let (store, sessionId) = emptyStoreWithSession()
        let client = StubChatAPIClient(store: store)
        _ = try await client
            .sendTextMessage(
                sessionId: sessionId,
                text: "one",
                useKnowledgeBase: false
            )
        _ = try await client
            .sendTextMessage(
                sessionId: sessionId,
                text: "two",
                useKnowledgeBase: false
            )

        let viewModel
            = ChatViewModel(session: makeSession(id: sessionId), client: client)
        await viewModel.load()

        XCTAssertFalse(viewModel.isLoading)
        XCTAssertEqual(viewModel.messages.count, 4)
        XCTAssertEqual(viewModel.totalCount, 4)
    }

    func testLoadOlder_prependsPageAndPreservesScrollIntent() async throws {
        let (store, sessionId) = emptyStoreWithSession()
        let client = StubChatAPIClient(store: store)
        for index in 1 ... 7 {
            _ = try await client.sendTextMessage(
                sessionId: sessionId,
                text: "msg \(index)",
                useKnowledgeBase: false
            )
        }

        let viewModel
            = ChatViewModel(session: makeSession(id: sessionId), client: client)
        await viewModel.load()
        let anchorId = viewModel.messages.first?.id
        XCTAssertNotNil(anchorId)
        XCTAssertTrue(viewModel.hasMoreOlder)

        await viewModel.loadOlder()

        XCTAssertFalse(viewModel.isLoadingOlder)
        XCTAssertEqual(viewModel.messages.count, 10)
        if case .preserve(let messageId) = viewModel.scrollIntent {
            XCTAssertEqual(messageId, anchorId)
        } else {
            XCTFail("Expected preserve scroll intent")
        }
    }

    func testSend_emptyDraft_isNoOp() async {
        let (store, sessionId) = emptyStoreWithSession()
        let client = StubChatAPIClient(store: store)
        let viewModel
            = ChatViewModel(session: makeSession(id: sessionId), client: client)
        viewModel.draft = "   "

        await viewModel.send()

        XCTAssertEqual(viewModel.assistantReplyPhase, .idle)
        XCTAssertFalse(viewModel.isSending)
        XCTAssertTrue(viewModel.messages.isEmpty)
    }

    func testClearError() {
        let client
            = StubChatAPIClient(store: InMemoryKBStore(demoSession: false))
        let viewModel = ChatViewModel(session: makeSession(), client: client)
        viewModel.reportError("boom")
        viewModel.clearError()
        XCTAssertNil(viewModel.errorMessage)
    }

    func testLoadOlder_skipsWhenHasMoreOlderIsFalse() async throws {
        let (store, sessionId) = emptyStoreWithSession()
        let client = StubChatAPIClient(store: store)
        let viewModel
            = ChatViewModel(session: makeSession(id: sessionId), client: client)
        await viewModel.load()
        viewModel.hasMoreOlder = false
        let before = viewModel.messages.count

        await viewModel.loadOlder()

        XCTAssertEqual(viewModel.messages.count, before)
    }

    func testLoadOlder_skipsWhenAlreadyLoadingOlder() async throws {
        let (store, sessionId) = emptyStoreWithSession()
        let client = StubChatAPIClient(store: store)
        let viewModel
            = ChatViewModel(session: makeSession(id: sessionId), client: client)
        viewModel.isLoadingOlder = true

        await viewModel.loadOlder()

        XCTAssertTrue(viewModel.messages.isEmpty)
    }

    func testLoadOlder_skipsWhenInitialLoadInProgress() async {
        let client
            = StubChatAPIClient(store: InMemoryKBStore(demoSession: false))
        let viewModel = ChatViewModel(session: makeSession(), client: client)
        viewModel.isLoading = true
        viewModel.hasMoreOlder = true
        viewModel.messages = [
            KBMessage(id: "m1", role: .user, content: "x", createdAt: Date())
        ]

        await viewModel.loadOlder()

        XCTAssertEqual(viewModel.messages.count, 1)
    }

    func testLoadOlder_skipsWhenNoAnchorMessage() async {
        let client
            = StubChatAPIClient(store: InMemoryKBStore(demoSession: false))
        let viewModel = ChatViewModel(session: makeSession(), client: client)
        viewModel.hasMoreOlder = true

        await viewModel.loadOlder()

        XCTAssertTrue(viewModel.messages.isEmpty)
    }

    func testApplyExternalAssistantPhase_idleDoesNotScroll() {
        let client
            = StubChatAPIClient(store: InMemoryKBStore(demoSession: false))
        let viewModel = ChatViewModel(session: makeSession(), client: client)
        viewModel.applyExternalAssistantPhase(.idle)
        XCTAssertEqual(viewModel.scrollIntent, .none)
    }

    func testAcknowledgeScrollIntent_clearsIntent() {
        let client
            = StubChatAPIClient(store: InMemoryKBStore(demoSession: false))
        let viewModel = ChatViewModel(session: makeSession(), client: client)
        viewModel.scrollIntent = .scrollToBottom
        viewModel.acknowledgeScrollIntent()
        XCTAssertEqual(viewModel.scrollIntent, .none)
    }

    func testLoad_onFetchError_setsErrorMessage() async {
        let client = FailingFetchChatAPIClient()
        let viewModel
            = ChatViewModel(session: makeSession(id: "missing"), client: client)
        await viewModel.load()
        XCTAssertNotNil(viewModel.errorMessage)
        XCTAssertTrue(viewModel.messages.isEmpty)
    }

    func testReloadLatestWindow_onFetchError_setsErrorMessage() async {
        let client = FailingFetchChatAPIClient()
        let viewModel
            = ChatViewModel(session: makeSession(id: "missing"), client: client)
        await viewModel.reloadLatestWindow()
        XCTAssertNotNil(viewModel.errorMessage)
    }

    func testSendAttachment_reloadsThread() async throws {
        let (store, sessionId) = emptyStoreWithSession()
        let client = StubChatAPIClient(store: store)
        let viewModel
            = ChatViewModel(session: makeSession(id: sessionId), client: client)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(UUID().uuidString).txt")
        try "hello".write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }

        await viewModel.sendAttachment(
            fileURL: url,
            filename: "test.txt",
            mimeType: "text/plain"
        )

        XCTAssertNil(viewModel.errorMessage)
        XCTAssertFalse(viewModel.isSending)
        XCTAssertFalse(viewModel.messages.isEmpty)
    }

    func testLoadOlder_onFetchError_setsErrorMessage() async throws {
        let (store, sessionId) = emptyStoreWithSession()
        for index in 1 ... 7 {
            _ = try await StubChatAPIClient(store: store).sendTextMessage(
                sessionId: sessionId,
                text: "msg \(index)",
                useKnowledgeBase: false
            )
        }
        let client = FailingOlderFetchChatAPIClient(store: store)
        let viewModel
            = ChatViewModel(session: makeSession(id: sessionId), client: client)
        await viewModel.load()
        let countBefore = viewModel.messages.count

        await viewModel.loadOlder()

        XCTAssertEqual(viewModel.messages.count, countBefore)
        XCTAssertNotNil(viewModel.errorMessage)
    }
}
