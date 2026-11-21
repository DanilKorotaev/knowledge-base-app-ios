import Foundation
@testable import KnowledgeBaseApp

@MainActor
final class FailingStreamChatAPIClient:
    ChatAPIClientProtocol, @unchecked Sendable {
    let store: InMemoryKBStore

    init(store: InMemoryKBStore) {
        self.store = store
    }

    func fetchMessagesPage(
        sessionId: String,
        limit: Int,
        beforeMessageId: String?
    ) async throws -> KBMessagesPage {
        KBMessagesPage(
            messages: store.messages(for: sessionId),
            total: 0,
            hasMoreOlder: false
        )
    }

    func sendTextMessage(
        sessionId: String,
        text: String,
        useKnowledgeBase: Bool
    ) async throws -> [KBMessage] {
        []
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
    ) async throws -> String {
        "ok"
    }

    func sendVoiceRecording(
        sessionId: String,
        audioFileURL: URL,
        transcriptionHint: String,
        useKnowledgeBase: Bool
    ) async throws -> VoiceRecordingSendResult {
        VoiceRecordingSendResult(messages: [], transcription: transcriptionHint)
    }

    func streamTextMessage(
        sessionId: String,
        text: String,
        useKnowledgeBase: Bool
    ) async throws -> AsyncThrowingStream<AssistantStreamEvent, Error> {
        AsyncThrowingStream { continuation in
            continuation.finish(throwing: URLError(.notConnectedToInternet))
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

@MainActor
final class SlowStreamChatAPIClient:
    ChatAPIClientProtocol, @unchecked Sendable {
    let store: InMemoryKBStore
    let delayNanoseconds: UInt64

    init(store: InMemoryKBStore, delayNanoseconds: UInt64) {
        self.store = store
        self.delayNanoseconds = delayNanoseconds
    }

    func fetchMessagesPage(
        sessionId: String,
        limit: Int,
        beforeMessageId: String?
    ) async throws -> KBMessagesPage {
        KBMessagesPage(
            messages: store.messages(for: sessionId),
            total: 0,
            hasMoreOlder: false
        )
    }

    func sendTextMessage(
        sessionId: String,
        text: String,
        useKnowledgeBase: Bool
    ) async throws -> [KBMessage] {
        []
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
    ) async throws -> String {
        "ok"
    }

    func sendVoiceRecording(
        sessionId: String,
        audioFileURL: URL,
        transcriptionHint: String,
        useKnowledgeBase: Bool
    ) async throws -> VoiceRecordingSendResult {
        VoiceRecordingSendResult(messages: [], transcription: transcriptionHint)
    }

    func streamTextMessage(
        sessionId: String,
        text: String,
        useKnowledgeBase: Bool
    ) async throws -> AsyncThrowingStream<AssistantStreamEvent, Error> {
        AsyncThrowingStream { continuation in
            Task {
                try? await Task.sleep(nanoseconds: delayNanoseconds)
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

@MainActor
final class InMemoryChatAPIClient: ChatAPIClientProtocol, @unchecked Sendable {
    let store: InMemoryKBStore

    init(store: InMemoryKBStore) {
        self.store = store
    }

    func fetchMessagesPage(
        sessionId: String,
        limit: Int,
        beforeMessageId: String?
    ) async throws -> KBMessagesPage {
        KBMessagesPage(
            messages: store.messages(for: sessionId),
            total: 0,
            hasMoreOlder: false
        )
    }

    func sendTextMessage(
        sessionId: String,
        text: String,
        useKnowledgeBase: Bool
    ) async throws -> [KBMessage] {
        []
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
    ) async throws -> String {
        "ok"
    }

    func sendVoiceRecording(
        sessionId: String,
        audioFileURL: URL,
        transcriptionHint: String,
        useKnowledgeBase: Bool
    ) async throws -> VoiceRecordingSendResult {
        VoiceRecordingSendResult(messages: [], transcription: transcriptionHint)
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
