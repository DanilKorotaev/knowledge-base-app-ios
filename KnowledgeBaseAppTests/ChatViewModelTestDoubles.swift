import Foundation
@testable import KnowledgeBaseApp

// Test doubles for ChatViewModelTests. Kept out of that file so it stays under the file-length cap.
@MainActor
final class ChatViewModelTestsMemoryInFlightStore:
    InFlightReplyStoreProtocol, @unchecked Sendable {
    var map: [String: InFlightReplyState] = [:]

    func load(sessionId: String) -> InFlightReplyState? { map[sessionId] }
    func save(_ state: InFlightReplyState) { map[state.sessionId] = state }
    func updatePartial(sessionId: String, text: String) {
        guard var state = map[sessionId] else { return }
        state.partialText = text
        map[sessionId] = state
    }
    func clear(sessionId: String) { map.removeValue(forKey: sessionId) }
}

/// Blocks the stub stream after the first activity event until the test releases it.
private actor StreamDeltaGate {
    private var releaseWaiter: CheckedContinuation<Void, Never>?

    func waitForRelease() async {
        await withCheckedContinuation { releaseWaiter = $0 }
    }

    func release() {
        releaseWaiter?.resume()
        releaseWaiter = nil
    }
}

/// Emits activity SSE events before text deltas.
final class ActivityStreamChatAPIClient: ChatAPIClientProtocol {
    let store: InMemoryKBStore
    private let deltaGate = StreamDeltaGate()

    init(store: InMemoryKBStore) {
        self.store = store
    }

    func releaseHeldFirstStreamDelta() async {
        await deltaGate.release()
    }

    func fetchMessagesPage(
        sessionId: String,
        limit: Int,
        beforeMessageId: String?
    ) async throws -> KBMessagesPage {
        try await StubChatAPIClient(store: store).fetchMessagesPage(
            sessionId: sessionId,
            limit: limit,
            beforeMessageId: beforeMessageId
        )
    }

    func sendTextMessage(
        sessionId: String,
        text: String,
        useKnowledgeBase: Bool
    ) async throws -> [KBMessage] {
        try await StubChatAPIClient(store: store).sendTextMessage(
            sessionId: sessionId,
            text: text,
            useKnowledgeBase: useKnowledgeBase
        )
    }

    func sendAttachment(
        sessionId: String,
        fileURL: URL,
        filename: String,
        mimeType: String,
        useKnowledgeBase: Bool
    ) async throws -> [KBMessage] {
        try await StubChatAPIClient(store: store).sendAttachment(
            sessionId: sessionId,
            fileURL: fileURL,
            filename: filename,
            mimeType: mimeType,
            useKnowledgeBase: useKnowledgeBase
        )
    }

    func transcribeVoiceRecording(
        audioFileURL: URL,
        clientTranscriptionId: String?
    ) async throws -> String {
        try await StubChatAPIClient(store: store).transcribeVoiceRecording(
            audioFileURL: audioFileURL,
            clientTranscriptionId: clientTranscriptionId
        )
    }

    func sendVoiceRecording(
        sessionId: String,
        audioFileURL: URL,
        transcriptionHint: String,
        useKnowledgeBase: Bool
    ) async throws -> VoiceRecordingSendResult {
        try await StubChatAPIClient(store: store).sendVoiceRecording(
            sessionId: sessionId,
            audioFileURL: audioFileURL,
            transcriptionHint: transcriptionHint,
            useKnowledgeBase: useKnowledgeBase
        )
    }

    func streamTextMessage(
        sessionId: String,
        text: String,
        useKnowledgeBase: Bool
    ) async throws -> AsyncThrowingStream<AssistantStreamEvent, Error> {
        _ = try await StubChatAPIClient(store: store).sendTextMessage(
            sessionId: sessionId,
            text: text,
            useKnowledgeBase: useKnowledgeBase
        )
        let gate = deltaGate
        return AsyncThrowingStream { continuation in
            continuation.yield(.activity(label: "Запускаю тесты…"))
            Task {
                await gate.waitForRelease()
                continuation.yield(.delta("Done"))
                continuation.finish()
            }
        }
    }

    func streamVoiceMessage(
        sessionId: String,
        audioFileURL: URL,
        text: String,
        useKnowledgeBase: Bool
    ) async throws -> AsyncThrowingStream<AssistantStreamEvent, Error> {
        try await streamTextMessage(
            sessionId: sessionId,
            text: text,
            useKnowledgeBase: useKnowledgeBase
        )
    }

    func streamComposedMessage(
        sessionId: String,
        draft: ChatComposerDraft,
        useKnowledgeBase: Bool
    ) async throws -> AsyncThrowingStream<AssistantStreamEvent, Error> {
        try await streamTextMessage(
            sessionId: sessionId,
            text: draft.trimmedText,
            useKnowledgeBase: useKnowledgeBase
        )
    }
}

/// Returns user-only history on the first fetch, then appends an assistant reply (simulates late server persistence).
final class DelayedAssistantReplyChatAPIClient:
    ChatAPIClientProtocol, @unchecked Sendable {
    let store: InMemoryKBStore
    private var fetchCount = 0
    private let lock = NSLock()

    init(store: InMemoryKBStore) {
        self.store = store
    }

    func fetchMessagesPage(
        sessionId: String,
        limit: Int,
        beforeMessageId: String?
    ) async throws -> KBMessagesPage {
        lock.lock()
        fetchCount += 1
        let count = fetchCount
        lock.unlock()

        if count >= 1 {
            var list = store.messages(for: sessionId)
            if list.last?.role == .user {
                list.append(
                    KBMessage(
                        id: UUID().uuidString,
                        role: .assistant,
                        content: "Late assistant reply",
                        createdAt: Date()
                    )
                )
                store.replaceMessages(list, sessionId: sessionId)
            }
        }

        return try await StubChatAPIClient(store: store).fetchMessagesPage(
            sessionId: sessionId,
            limit: limit,
            beforeMessageId: beforeMessageId
        )
    }

    func sendTextMessage(
        sessionId: String,
        text: String,
        useKnowledgeBase: Bool
    ) async throws -> [KBMessage] {
        try await StubChatAPIClient(store: store).sendTextMessage(
            sessionId: sessionId,
            text: text,
            useKnowledgeBase: useKnowledgeBase
        )
    }

    func sendAttachment(
        sessionId: String,
        fileURL: URL,
        filename: String,
        mimeType: String,
        useKnowledgeBase: Bool
    ) async throws -> [KBMessage] {
        try await StubChatAPIClient(store: store).sendAttachment(
            sessionId: sessionId,
            fileURL: fileURL,
            filename: filename,
            mimeType: mimeType,
            useKnowledgeBase: useKnowledgeBase
        )
    }

    func transcribeVoiceRecording(
        audioFileURL: URL,
        clientTranscriptionId: String?
    ) async throws -> String {
        try await StubChatAPIClient(store: store).transcribeVoiceRecording(
            audioFileURL: audioFileURL,
            clientTranscriptionId: clientTranscriptionId
        )
    }

    func sendVoiceRecording(
        sessionId: String,
        audioFileURL: URL,
        transcriptionHint: String,
        useKnowledgeBase: Bool
    ) async throws -> VoiceRecordingSendResult {
        try await StubChatAPIClient(store: store).sendVoiceRecording(
            sessionId: sessionId,
            audioFileURL: audioFileURL,
            transcriptionHint: transcriptionHint,
            useKnowledgeBase: useKnowledgeBase
        )
    }

    func streamTextMessage(
        sessionId: String,
        text: String,
        useKnowledgeBase: Bool
    ) async throws -> AsyncThrowingStream<AssistantStreamEvent, Error> {
        try await StubChatAPIClient(store: store).streamTextMessage(
            sessionId: sessionId,
            text: text,
            useKnowledgeBase: useKnowledgeBase
        )
    }

    func streamVoiceMessage(
        sessionId: String,
        audioFileURL: URL,
        text: String,
        useKnowledgeBase: Bool
    ) async throws -> AsyncThrowingStream<AssistantStreamEvent, Error> {
        try await StubChatAPIClient(store: store).streamVoiceMessage(
            sessionId: sessionId,
            audioFileURL: audioFileURL,
            text: text,
            useKnowledgeBase: useKnowledgeBase
        )
    }

    func streamComposedMessage(
        sessionId: String,
        draft: ChatComposerDraft,
        useKnowledgeBase: Bool
    ) async throws -> AsyncThrowingStream<AssistantStreamEvent, Error> {
        try await StubChatAPIClient(store: store).streamComposedMessage(
            sessionId: sessionId,
            draft: draft,
            useKnowledgeBase: useKnowledgeBase
        )
    }
}
