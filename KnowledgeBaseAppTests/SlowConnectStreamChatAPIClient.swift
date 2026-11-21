import Foundation
@testable import KnowledgeBaseApp

/// Defers returning the SSE stream (simulates waiting for HTTP headers from prod API).
struct SlowConnectStreamChatAPIClient: ChatAPIClientProtocol {
    let store: InMemoryKBStore
    var connectDelayNanoseconds: UInt64 = 0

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
        []
    }

    func transcribeVoiceRecording(
        audioFileURL: URL,
        clientTranscriptionId: String?
    ) async throws -> String { "" }

    func sendVoiceRecording(
        sessionId: String,
        audioFileURL: URL,
        transcriptionHint: String,
        useKnowledgeBase: Bool
    ) async throws -> VoiceRecordingSendResult {
        VoiceRecordingSendResult(messages: [], transcription: nil)
    }

    func streamTextMessage(
        sessionId: String,
        text: String,
        useKnowledgeBase: Bool
    ) async throws -> AsyncThrowingStream<AssistantStreamEvent, Error> {
        if connectDelayNanoseconds > 0 {
            try await Task.sleep(nanoseconds: connectDelayNanoseconds)
        }
        return try await StubChatAPIClient(store: store).streamTextMessage(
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
        try await StubChatAPIClient(store: store).streamComposedMessage(
            sessionId: sessionId,
            draft: draft,
            useKnowledgeBase: useKnowledgeBase
        )
    }
}

/// Yields a stream that fails immediately after the user message is queued.
struct ChatStreamFailingAPIClient: ChatAPIClientProtocol {
    struct StreamError: Error, LocalizedError {
        var errorDescription: String? { "Stream failed" }
    }

    let store: InMemoryKBStore

    func fetchMessagesPage(
        sessionId: String,
        limit: Int,
        beforeMessageId: String?
    ) async throws -> KBMessagesPage {
        let messages = store.messages(for: sessionId)
        return KBMessagesPage(
            messages: messages,
            total: messages.count,
            hasMoreOlder: false
        )
    }

    func sendTextMessage(
        sessionId: String,
        text: String,
        useKnowledgeBase: Bool
    ) async throws -> [KBMessage] {
        store.messages(for: sessionId)
    }

    func sendAttachment(
        sessionId: String,
        fileURL: URL,
        filename: String,
        mimeType: String,
        useKnowledgeBase: Bool
    ) async throws -> [KBMessage] {
        []
    }

    func transcribeVoiceRecording(
        audioFileURL: URL,
        clientTranscriptionId: String?
    ) async throws -> String { "" }

    func sendVoiceRecording(
        sessionId: String,
        audioFileURL: URL,
        transcriptionHint: String,
        useKnowledgeBase: Bool
    ) async throws -> VoiceRecordingSendResult {
        VoiceRecordingSendResult(messages: [], transcription: nil)
    }

    func streamTextMessage(
        sessionId: String,
        text: String,
        useKnowledgeBase: Bool
    ) async throws -> AsyncThrowingStream<AssistantStreamEvent, Error> {
        AsyncThrowingStream { continuation in
            continuation.finish(throwing: StreamError())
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

struct FailingFetchChatAPIClient: ChatAPIClientProtocol {
    struct FetchError: Error, LocalizedError {
        var errorDescription: String? { "Fetch failed" }
    }

    func fetchMessagesPage(
        sessionId: String,
        limit: Int,
        beforeMessageId: String?
    ) async throws -> KBMessagesPage {
        throw FetchError()
    }

    func sendTextMessage(
        sessionId: String,
        text: String,
        useKnowledgeBase: Bool
    ) async throws -> [KBMessage] { [] }

    func sendAttachment(
        sessionId: String,
        fileURL: URL,
        filename: String,
        mimeType: String,
        useKnowledgeBase: Bool
    ) async throws -> [KBMessage] {
        []
    }

    func transcribeVoiceRecording(
        audioFileURL: URL,
        clientTranscriptionId: String?
    ) async throws -> String { "" }

    func sendVoiceRecording(
        sessionId: String,
        audioFileURL: URL,
        transcriptionHint: String,
        useKnowledgeBase: Bool
    ) async throws -> VoiceRecordingSendResult {
        VoiceRecordingSendResult(messages: [], transcription: nil)
    }

    func streamTextMessage(
        sessionId: String,
        text: String,
        useKnowledgeBase: Bool
    ) async throws -> AsyncThrowingStream<AssistantStreamEvent, Error> {
        AsyncThrowingStream { $0.finish() }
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

struct FailingOlderFetchChatAPIClient: ChatAPIClientProtocol {
    let store: InMemoryKBStore

    func fetchMessagesPage(
        sessionId: String,
        limit: Int,
        beforeMessageId: String?
    ) async throws -> KBMessagesPage {
        if beforeMessageId != nil {
            throw FailingFetchChatAPIClient.FetchError()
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
        []
    }

    func transcribeVoiceRecording(
        audioFileURL: URL,
        clientTranscriptionId: String?
    ) async throws -> String { "" }

    func sendVoiceRecording(
        sessionId: String,
        audioFileURL: URL,
        transcriptionHint: String,
        useKnowledgeBase: Bool
    ) async throws -> VoiceRecordingSendResult {
        VoiceRecordingSendResult(messages: [], transcription: nil)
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
        try await StubChatAPIClient(store: store).streamComposedMessage(
            sessionId: sessionId,
            draft: draft,
            useKnowledgeBase: useKnowledgeBase
        )
    }
}

actor FetchLimitRecorder {
    private var limits: [Int] = []

    func append(_ value: Int) {
        limits.append(value)
    }

    func lastLimit() -> Int? {
        limits.last
    }
}

struct LimitProbeChatAPIClient: ChatAPIClientProtocol {
    let store: InMemoryKBStore
    let recorder: FetchLimitRecorder

    func fetchMessagesPage(
        sessionId: String,
        limit: Int,
        beforeMessageId: String?
    ) async throws -> KBMessagesPage {
        await recorder.append(limit)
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
