@testable import KnowledgeBaseApp
import XCTest

final class ComposerDraftStoreTests: XCTestCase {
    private var store: ComposerDraftStore!
    private var tempRoot: URL!

    override func setUpWithError() throws {
        tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent(
                "composer-draft-store-\(UUID().uuidString)",
                isDirectory: true
            )
        store = ComposerDraftStore(baseURL: tempRoot)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: tempRoot)
    }

    func testSaveAndLoadRoundTrip() throws {
        let sessionId = "session-42"
        let audio = tempRoot.appendingPathComponent("voice.m4a")
        try Data("audio".utf8).write(to: audio)

        var draft = ChatComposerDraft()
        draft.text = "Черновик с голосом"
        draft.voiceClips = [
            PendingVoiceClip(audioURL: audio, transcriptionSegment: "la la la")
        ]
        let pending = [
            PendingVoiceCapture(
                audioURL: audio,
                state: .failed(message: "Нет подключения к интернету.")
            )
        ]

        let saved = try XCTUnwrap(
            store.save(
                sessionId: sessionId,
                draft: draft,
                pendingVoiceCaptures: pending
            )
        )
        let loaded = try XCTUnwrap(store.load(sessionId: sessionId))

        XCTAssertEqual(loaded.draft.text, saved.draft.text)
        XCTAssertEqual(loaded.draft.voiceClips.count, 1)
        XCTAssertEqual(loaded.pendingVoiceCaptures.count, 1)
        XCTAssertTrue(
            FileManager.default
                .fileExists(atPath: loaded.draft.voiceClips[0].audioURL.path)
        )
    }

    func testClearRemovesStoredDraft() throws {
        let sessionId = "session-clear"
        var draft = ChatComposerDraft()
        draft.text = "temp"

        _ = store
            .save(sessionId: sessionId, draft: draft, pendingVoiceCaptures: [])
        XCTAssertNotNil(store.load(sessionId: sessionId))

        store.clear(sessionId: sessionId)
        XCTAssertNil(store.load(sessionId: sessionId))
    }

    func testListNonEmptyLocalDrafts_includesDraftPrefixOnly() throws {
        let localId = KBSession.localDraftIDPrefix + UUID().uuidString
        var local = ChatComposerDraft()
        local.text = "Свайп назад сохраняет"
        _ = store
            .save(sessionId: localId, draft: local, pendingVoiceCaptures: [])

        var server = ChatComposerDraft()
        server.text = "обычная сессия"
        _ = store.save(sessionId: "42", draft: server, pendingVoiceCaptures: [])

        let emptyLocal = KBSession.localDraftIDPrefix + UUID().uuidString
        // Empty save clears — should not appear
        _ = store.save(
            sessionId: emptyLocal,
            draft: ChatComposerDraft(),
            pendingVoiceCaptures: []
        )

        let listed = store.listNonEmptyLocalDrafts()
        XCTAssertEqual(listed.map(\.sessionId), [localId])
        XCTAssertEqual(listed.first?.draft.text, "Свайп назад сохраняет")
    }

    func testEmptyDraftClearsStore() {
        let sessionId = "session-empty"
        var draft = ChatComposerDraft()
        draft.text = "x"
        _ = store
            .save(sessionId: sessionId, draft: draft, pendingVoiceCaptures: [])

        draft.text = ""
        XCTAssertNil(
            store.save(
                sessionId: sessionId,
                draft: draft,
                pendingVoiceCaptures: []
            )
        )
        XCTAssertNil(store.load(sessionId: sessionId))
    }

    func testMergeAppendsTextAndAttachments() throws {
        let sessionId = "session-merge"
        var first = ChatComposerDraft()
        first.text = "Hello"
        _ = store
            .save(sessionId: sessionId, draft: first, pendingVoiceCaptures: [])

        let fileA = tempRoot.appendingPathComponent("a.pdf")
        try Data("pdf-a".utf8).write(to: fileA)
        let attachmentA = PendingAttachment(
            localURL: fileA,
            kind: .file,
            filename: "a.pdf",
            mimeType: "application/pdf",
            fileSize: 5
        )

        let merged = try XCTUnwrap(
            store.merge(
                sessionId: sessionId,
                text: "World",
                attachments: [attachmentA]
            )
        )
        XCTAssertEqual(merged.draft.text, "Hello\nWorld")
        XCTAssertEqual(merged.draft.attachments.count, 1)
        XCTAssertEqual(merged.draft.attachments[0].filename, "a.pdf")

        let fileB = tempRoot.appendingPathComponent("b.png")
        try Data("png".utf8).write(to: fileB)
        let attachmentB = PendingAttachment(
            localURL: fileB,
            kind: .image,
            filename: "b.png",
            mimeType: "image/png",
            fileSize: 3
        )
        let again = try XCTUnwrap(
            store.merge(
                sessionId: sessionId,
                text: nil,
                attachments: [attachmentB]
            )
        )
        XCTAssertEqual(again.draft.text, "Hello\nWorld")
        XCTAssertEqual(
            again.draft.attachments.map(\.filename),
            ["a.pdf", "b.png"]
        )
    }

    func testMergeStopsAtAttachmentLimit() throws {
        let sessionId = "session-limit"
        var attachments: [PendingAttachment] = []
        for index in 0..<ComposerAttachmentLimits.maxFileAttachments {
            let url = tempRoot.appendingPathComponent("f\(index).bin")
            try Data("x".utf8).write(to: url)
            attachments.append(
                PendingAttachment(
                    localURL: url,
                    kind: .file,
                    filename: "f\(index).bin",
                    mimeType: "application/octet-stream",
                    fileSize: 1
                )
            )
        }
        var draft = ChatComposerDraft()
        draft.attachments = attachments
        _ = store
            .save(sessionId: sessionId, draft: draft, pendingVoiceCaptures: [])

        let extra = tempRoot.appendingPathComponent("extra.bin")
        try Data("y".utf8).write(to: extra)
        let merged = try XCTUnwrap(
            store.merge(
                sessionId: sessionId,
                text: "note",
                attachments: [
                    PendingAttachment(
                        localURL: extra,
                        kind: .file,
                        filename: "extra.bin",
                        mimeType: "application/octet-stream",
                        fileSize: 1
                    )
                ]
            )
        )
        XCTAssertEqual(
            merged.draft.attachments.count,
            ComposerAttachmentLimits.maxFileAttachments
        )
        XCTAssertEqual(merged.draft.text, "note")
    }
}

final class ComposerDraftMergerTests: XCTestCase {
    func testMergerAppendsTextAndAttachmentsWithoutTouchingDisk() throws {
        var existing = ChatComposerDraft()
        existing.text = "Old"
        let file = FileManager.default.temporaryDirectory
            .appendingPathComponent("merge-\(UUID().uuidString).jpg")
        try Data("x".utf8).write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }

        let merged = ComposerDraftMerger.merge(
            existing: existing,
            text: "New",
            attachments: [
                PendingAttachment(
                    localURL: file,
                    kind: .image,
                    filename: "new.jpg",
                    mimeType: "image/jpeg",
                    fileSize: 1
                )
            ]
        )
        XCTAssertEqual(merged.text, "Old\nNew")
        XCTAssertEqual(merged.attachments.map(\.filename), ["new.jpg"])
        XCTAssertEqual(existing.text, "Old")
        XCTAssertTrue(existing.attachments.isEmpty)
    }
}

final class AppGroupComposerDraftMigrationTests: XCTestCase {
    func testMigratesLegacyDraftsOnceAndIsIdempotent() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(
            "app-group-migrate-\(UUID().uuidString)",
            isDirectory: true
        )
        defer { try? fm.removeItem(at: root) }

        let destination = root
            .appendingPathComponent("KBComposerDrafts", isDirectory: true)
        let legacy = root.appendingPathComponent(
            "Legacy/KBComposerDrafts",
            isDirectory: true
        )
        try fm
            .createDirectory(at: destination, withIntermediateDirectories: true)
        try fm.createDirectory(
            at: legacy.appendingPathComponent("session1", isDirectory: true),
            withIntermediateDirectories: true
        )
        try Data("ok".utf8).write(
            to: legacy.appendingPathComponent("session1/manifest.json")
        )

        AppGroupContainer.migrateLegacyComposerDraftsIfNeeded(
            to: destination,
            fileManager: fm,
            legacyRoot: legacy
        )
        XCTAssertTrue(
            fm.fileExists(
                atPath: destination
                    .appendingPathComponent("session1/manifest.json").path
            )
        )
        XCTAssertTrue(
            fm.fileExists(
                atPath: destination
                    .appendingPathComponent(".migrated-from-app-support").path
            )
        )

        try fm.removeItem(at: destination.appendingPathComponent("session1"))
        AppGroupContainer.migrateLegacyComposerDraftsIfNeeded(
            to: destination,
            fileManager: fm,
            legacyRoot: legacy
        )
        XCTAssertFalse(
            fm.fileExists(
                atPath: destination.appendingPathComponent("session1").path
            )
        )
    }
}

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

    /// Leave/reopen while send is in flight must not put the pre-send draft back in the field.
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

        // Destroy/recreate ViewModel like popping ChatView and opening again.
        let reopened = ChatViewModel(
            session: session,
            client: client,
            composerDraftStore: draftStore
        )
        XCTAssertTrue(
            reopened.composerDraft.trimmedText.isEmpty,
            "Reopen mid-send must not restore the pre-send draft into the composer"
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

        // Restorable manifest is cleared on send start; Retry keeps the draft snapshot.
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
