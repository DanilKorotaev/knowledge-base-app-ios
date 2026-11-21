@testable import KnowledgeBaseApp
import XCTest

extension ChatViewModelTests {
    func testResumeAwaitingReplyIfNeeded_pollsUntilAssistantAppears()
        async throws {
        let (store, sessionId) = emptyStoreWithSession()
        let user = KBMessage(
            id: "user-1",
            role: .user,
            content: "hi",
            createdAt: Date()
        )
        store.replaceMessages([user], sessionId: sessionId)

        let client = DelayedAssistantReplyChatAPIClient(store: store)
        let inFlight = ChatViewModelTestsMemoryInFlightStore()
        inFlight
            .save(
                InFlightReplyState(
                    sessionId: sessionId,
                    startedAt: Date(),
                    partialText: nil
                )
            )
        let viewModel = ChatViewModel(
            session: makeSession(id: sessionId),
            client: client,
            inFlightReplyStore: inFlight
        )
        viewModel.messages = [user]

        XCTAssertEqual(viewModel.messages.last?.role, .user)
        let resumed = await viewModel.resumeAwaitingReplyIfNeeded()

        XCTAssertTrue(resumed)
        XCTAssertEqual(viewModel.messages.last?.role, .assistant)
        XCTAssertEqual(viewModel.assistantReplyPhase, .idle)
        XCTAssertNil(inFlight.load(sessionId: sessionId))
    }

    func testResumeAwaitingReplyIfNeeded_ignoresStaleOrphanUserWithoutMarker()
        async throws {
        let (store, sessionId) = emptyStoreWithSession()
        let stale = Date().addingTimeInterval(-60 * 60)
        let user = KBMessage(
            id: "user-stale",
            role: .user,
            content: "old",
            createdAt: stale
        )
        store.replaceMessages([user], sessionId: sessionId)

        let client = StubChatAPIClient(store: store)
        let viewModel
            = ChatViewModel(session: makeSession(id: sessionId), client: client)
        viewModel.messages = [user]
        viewModel.assistantReplyPhase = .waiting

        let resumed = await viewModel.resumeAwaitingReplyIfNeeded()

        XCTAssertFalse(resumed)
        XCTAssertEqual(viewModel.assistantReplyPhase, .idle)
    }

    func testPollExhausted_clearsWaitingInsteadOfSpinningForever()
        async throws {
        let (store, sessionId) = emptyStoreWithSession()
        let user = KBMessage(
            id: "user-1",
            role: .user,
            content: "hi",
            createdAt: Date()
        )
        store.replaceMessages([user], sessionId: sessionId)

        let client = StubChatAPIClient(store: store)
        let inFlight = ChatViewModelTestsMemoryInFlightStore()
        inFlight
            .save(
                InFlightReplyState(
                    sessionId: sessionId,
                    startedAt: Date(),
                    partialText: nil
                )
            )
        let viewModel = ChatViewModel(
            session: makeSession(id: sessionId),
            client: client,
            inFlightReplyStore: inFlight
        )
        viewModel.messages = [user]
        viewModel.replyPollMaxAttempts = 2
        viewModel.replyPollIntervalNanoseconds = 0

        let resumed = await viewModel.resumeAwaitingReplyIfNeeded()

        XCTAssertTrue(resumed)
        XCTAssertEqual(viewModel.assistantReplyPhase, .idle)
        XCTAssertNil(inFlight.load(sessionId: sessionId))
    }

    func testSendText_showsCursorActivityUntilFirstDelta() async throws {
        let (store, sessionId) = emptyStoreWithSession()
        let client = ActivityStreamChatAPIClient(store: store)
        let viewModel
            = ChatViewModel(session: makeSession(id: sessionId), client: client)
        await viewModel.load()
        viewModel.draft = "run tests"

        let sendTask = Task { await viewModel.send() }
        await waitUntil { viewModel.cursorActivityLabel == "Запускаю тесты…" }
        XCTAssertEqual(viewModel.assistantReplyPhase, .waiting)

        await client.releaseHeldFirstStreamDelta()
        await sendTask.value

        XCTAssertNil(viewModel.cursorActivityLabel)
        XCTAssertEqual(viewModel.assistantReplyPhase, .idle)
    }

    /// Yields the main actor until `predicate` is true or `timeout` elapses.
    private func waitUntil(
        timeout: Duration = .seconds(2),
        file: StaticString = #filePath,
        line: UInt = #line,
        _ predicate: @MainActor () -> Bool
    ) async {
        let clock = ContinuousClock()
        let deadline = clock.now + timeout
        while !predicate() {
            if clock.now >= deadline {
                XCTFail(
                    "Timed out waiting for condition",
                    file: file,
                    line: line
                )
                return
            }
            await Task.yield()
        }
    }

    func testReloadLatestWindow_capsFetchLimitTo100() async throws {
        let (store, sessionId) = emptyStoreWithSession()
        let recorder = FetchLimitRecorder()
        let client = LimitProbeChatAPIClient(store: store, recorder: recorder)
        for index in 1 ... 60 {
            _ = try await StubChatAPIClient(store: store).sendTextMessage(
                sessionId: sessionId,
                text: "msg \(index)",
                useKnowledgeBase: false
            )
        }

        let viewModel
            = ChatViewModel(session: makeSession(id: sessionId), client: client)
        viewModel.messages = store.messages(for: sessionId)
        await viewModel.reloadLatestWindow()

        let latest = await recorder.lastLimit()
        XCTAssertEqual(latest, 100)
    }

    func testReloadLatestWindow_dropsOptimisticUserWhenServerHasMatchingUser()
        async throws {
        let (store, sessionId) = emptyStoreWithSession()
        _ = try await StubChatAPIClient(store: store).sendTextMessage(
            sessionId: sessionId,
            text: "hello once",
            useKnowledgeBase: false
        )
        let serverMessages = store.messages(for: sessionId)
        let client = StubChatAPIClient(store: store)
        let viewModel
            = ChatViewModel(session: makeSession(id: sessionId), client: client)
        viewModel.messages = [
            KBMessage(
                id: "kb-optimistic-1",
                role: .user,
                content: "hello once",
                createdAt: Date()
            )
        ] + serverMessages

        await viewModel.reloadLatestWindow()

        let userMessages = viewModel.messages.filter { $0.role == .user }
        XCTAssertEqual(userMessages.count, 1)
        XCTAssertFalse(userMessages[0].id.hasPrefix("kb-optimistic-"))
        XCTAssertEqual(viewModel.assistantReplyPhase, .idle)
    }

    func testReloadLatestWindow_keepsOptimisticWhenHistoryAlreadyHasUser()
        async throws {
        let (store, sessionId) = emptyStoreWithSession()
        _ = try await StubChatAPIClient(store: store).sendTextMessage(
            sessionId: sessionId,
            text: "old turn",
            useKnowledgeBase: false
        )
        let serverMessages = store.messages(for: sessionId)
        let client = StubChatAPIClient(store: store)
        let viewModel
            = ChatViewModel(session: makeSession(id: sessionId), client: client)
        // Simulate long chat: persisted history + in-flight optimistic that never reached the server.
        viewModel.messages = serverMessages + [
            KBMessage(
                id: "kb-optimistic-new",
                role: .user,
                content: "brand new send",
                createdAt: Date(),
                clientMessageId: "cccccccc-dddd-4eee-8fff-000000000001"
            )
        ]

        await viewModel.reloadLatestWindow()

        XCTAssertTrue(viewModel.messages.contains {
            $0.id == "kb-optimistic-new"
        })
        XCTAssertEqual(viewModel.messages.filter { $0.role == .user }.count, 2)
    }

    func testResumeAwaitingReply_clearsPlaceholderWhenAssistantInFeed()
        async throws {
        let (store, sessionId) = emptyStoreWithSession()
        let user = KBMessage(
            id: "user-1",
            role: .user,
            content: "hi",
            createdAt: Date()
        )
        let assistant = KBMessage(
            id: "assistant-1",
            role: .assistant,
            content: "Done with **files**",
            createdAt: Date()
        )
        store.replaceMessages([user, assistant], sessionId: sessionId)

        let client = StubChatAPIClient(store: store)
        let inFlight = ChatViewModelTestsMemoryInFlightStore()
        inFlight.save(
            InFlightReplyState(
                sessionId: sessionId,
                startedAt: Date(),
                partialText: "Done with"
            )
        )
        let viewModel = ChatViewModel(
            session: makeSession(id: sessionId),
            client: client,
            inFlightReplyStore: inFlight
        )
        viewModel.messages = [user]
        viewModel.assistantReplyPhase = .streaming(text: "Done with")

        _ = await viewModel.resumeAwaitingReplyIfNeeded()

        XCTAssertEqual(viewModel.messages.last?.role, .assistant)
        XCTAssertEqual(viewModel.assistantReplyPhase, .idle)
        XCTAssertNil(inFlight.load(sessionId: sessionId))
    }
}
