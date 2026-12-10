@testable import KnowledgeBaseApp
import XCTest

@MainActor
final class ChatViewModelComposerDraftTests: XCTestCase {
    func testRestoresDraftOnInit() throws {
        let storeRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent(
                "composer-draft-vm-\(UUID().uuidString)",
                isDirectory: true
            )
        let draftStore = ComposerDraftStore(baseURL: storeRoot)
        defer { try? FileManager.default.removeItem(at: storeRoot) }

        let session = KBSession(
            id: "draft-session",
            title: "Chat",
            messageCount: 0,
            updatedAt: nil
        )
        var draft = ChatComposerDraft()
        draft.text = "Несохранённое сообщение"
        _ = draftStore
            .save(sessionId: session.id, draft: draft, pendingVoiceCaptures: [])

        let client
            = InMemoryChatAPIClient(store: InMemoryKBStore(demoSession: false))
        let viewModel = ChatViewModel(
            session: session,
            client: client,
            composerDraftStore: draftStore
        )

        XCTAssertEqual(viewModel.composerDraft.text, "Несохранённое сообщение")
    }

    func testClearsDraftAfterSuccessfulSend() async throws {
        let storeRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent(
                "composer-draft-send-\(UUID().uuidString)",
                isDirectory: true
            )
        let draftStore = ComposerDraftStore(baseURL: storeRoot)
        defer { try? FileManager.default.removeItem(at: storeRoot) }

        let kbStore = InMemoryKBStore(demoSession: false)
        let session = KBSession(
            id: "send-session",
            title: "Chat",
            messageCount: 0,
            updatedAt: nil
        )
        let client = InMemoryChatAPIClient(store: kbStore)
        let viewModel = ChatViewModel(
            session: session,
            client: client,
            composerDraftStore: draftStore
        )
        viewModel.composerDraft.text = "Отправим и очистим"
        viewModel.persistComposerDraftNow()

        await viewModel.sendComposed()

        XCTAssertTrue(viewModel.composerDraft.trimmedText.isEmpty)
        XCTAssertNil(draftStore.load(sessionId: session.id))
    }

    func testClearsComposerImmediatelyWhileReplyStreams() async throws {
        let storeRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent(
                "composer-draft-inflight-\(UUID().uuidString)",
                isDirectory: true
            )
        let draftStore = ComposerDraftStore(baseURL: storeRoot)
        defer { try? FileManager.default.removeItem(at: storeRoot) }

        let audio = storeRoot.appendingPathComponent("voice.m4a")
        try Data("audio".utf8).write(to: audio)

        let kbStore = InMemoryKBStore(demoSession: false)
        let session = KBSession(
            id: "inflight-session",
            title: "Chat",
            messageCount: 0,
            updatedAt: nil
        )
        let client = SlowStreamChatAPIClient(
            store: kbStore,
            delayNanoseconds: 500_000_000
        )
        let viewModel = ChatViewModel(
            session: session,
            client: client,
            composerDraftStore: draftStore
        )
        viewModel.composerDraft.voiceClips = [
            PendingVoiceClip(audioURL: audio, transcriptionSegment: "Проверка "
                + "черновика")
        ]
        viewModel.composerDraft.appendTranscription("Проверка черновика")
        viewModel.persistComposerDraftNow()

        let sendTask = Task { await viewModel.sendComposed() }
        try await Task.sleep(nanoseconds: 50_000_000)

        XCTAssertTrue(viewModel.composerDraft.voiceClips.isEmpty)
        XCTAssertTrue(viewModel.composerDraft.trimmedText.isEmpty)
        XCTAssertNil(
            draftStore.load(sessionId: session.id),
            "Restorable draft must not survive send start"
        )
        XCTAssertTrue(viewModel.assistantReplyPhase.showsPlaceholder)

        await sendTask.value
        XCTAssertTrue(viewModel.composerDraft.voiceClips.isEmpty)
    }

    /// Leave/reopen mid-send must not refill the composer.
    func testReopenDuringInFlightSendDoesNotRefillComposer() async throws {
        let storeRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent(
                "composer-draft-reopen-\(UUID().uuidString)",
                isDirectory: true
            )
        let draftStore = ComposerDraftStore(baseURL: storeRoot)
        defer { try? FileManager.default.removeItem(at: storeRoot) }

        let kbStore = InMemoryKBStore(demoSession: false)
        let session = KBSession(
            id: "reopen-session",
            title: "Chat",
            messageCount: 0,
            updatedAt: nil
        )
        let client = SlowStreamChatAPIClient(
            store: kbStore,
            delayNanoseconds: 400_000_000
        )
        let viewModel = ChatViewModel(
            session: session,
            client: client,
            composerDraftStore: draftStore
        )
        viewModel.composerDraft.text = "Should not come back"
        viewModel.persistComposerDraftNow()
        XCTAssertNotNil(draftStore.load(sessionId: session.id))

        let sendTask = Task { await viewModel.sendComposed() }
        try await Task.sleep(nanoseconds: 80_000_000)

        XCTAssertTrue(viewModel.composerDraft.trimmedText.isEmpty)
        XCTAssertTrue(viewModel.assistantReplyPhase.showsPlaceholder)

        // Recreate ViewModel like leaving and reopening chat.
        let reopened = ChatViewModel(
            session: session,
            client: client,
            composerDraftStore: draftStore
        )
        XCTAssertTrue(
            reopened.composerDraft.trimmedText.isEmpty,
            "Reopen mid-send must not restore the pre-send draft "
                + "into the composer"
        )
        XCTAssertNil(
            draftStore.load(sessionId: session.id),
            "Restorable draft manifest must be cleared on send start"
        )

        await sendTask.value
        XCTAssertTrue(reopened.composerDraft.trimmedText.isEmpty)
        XCTAssertTrue(viewModel.composerDraft.trimmedText.isEmpty)
    }

    func testFailedSendKeepsDraftStoreFilesForRetry() async throws {
        let storeRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent(
                "composer-draft-fail-\(UUID().uuidString)",
                isDirectory: true
            )
        let draftStore = ComposerDraftStore(baseURL: storeRoot)
        defer { try? FileManager.default.removeItem(at: storeRoot) }

        let audio = storeRoot.appendingPathComponent("voice.m4a")
        try Data("audio".utf8).write(to: audio)

        let kbStore = InMemoryKBStore(demoSession: false)
        let session = KBSession(
            id: "fail-session",
            title: "Chat",
            messageCount: 0,
            updatedAt: nil
        )
        let client = FailingStreamChatAPIClient(store: kbStore)
        let viewModel = ChatViewModel(
            session: session,
            client: client,
            composerDraftStore: draftStore
        )
        viewModel.composerDraft.voiceClips = [
            PendingVoiceClip(audioURL: audio, transcriptionSegment: "retry me")
        ]
        viewModel.composerDraft.appendTranscription("retry me")
        viewModel.persistComposerDraftNow()

        await viewModel.sendComposed()

        // Manifest cleared on send start; Retry keeps the draft snapshot.
        XCTAssertNil(draftStore.load(sessionId: session.id))
        XCTAssertTrue(viewModel.composerDraft.trimmedText.isEmpty)
        XCTAssertTrue(viewModel.composerDraft.voiceClips.isEmpty)
        let retry = try XCTUnwrap(viewModel.pendingSendRetry)
        guard case let .draft(retryDraft) = retry.kind else {
            return XCTFail("Expected draft retry payload")
        }
        XCTAssertEqual(retryDraft.voiceClips.count, 1)
        XCTAssertTrue(
            FileManager.default.fileExists(
                atPath: retryDraft.voiceClips[0].audioURL.path
            ),
            "Voice file must remain for Retry after manifest clear"
        )
        // Optimistic bubble stays so Retry has an anchor.
        XCTAssertTrue(viewModel.messages.contains {
            $0.id.hasPrefix("kb-optimistic-")
        })
    }
}
