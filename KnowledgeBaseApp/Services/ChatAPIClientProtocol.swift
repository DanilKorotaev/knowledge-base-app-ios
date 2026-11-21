import Foundation

/// Messages and text send — separate surface from session list (`KnowledgeBaseAPIClientProtocol`).
protocol ChatAPIClientProtocol: Sendable {
    func fetchMessagesPage(
        sessionId: String,
        limit: Int,
        beforeMessageId: String?
    ) async throws -> KBMessagesPage
    /// Returns the full thread after appending user + assistant messages (stub) or server response (HTTP).
    func sendTextMessage(
        sessionId: String,
        text: String,
        useKnowledgeBase: Bool
    ) async throws -> [KBMessage]
    /// Photo or file attachment; real API will run Whisper / file pipeline.
    func sendAttachment(
        sessionId: String,
        fileURL: URL,
        filename: String,
        mimeType: String,
        useKnowledgeBase: Bool
    ) async throws -> [KBMessage]

    /// Whisper only — `POST /api/query/voice/transcribe` (no session / no assistant reply).
    /// Pass a stable `clientTranscriptionId` so server retries can reuse / coalesce Whisper.
    func transcribeVoiceRecording(
        audioFileURL: URL,
        clientTranscriptionId: String?
    ) async throws -> String

    /// Voice note: multipart to `POST /api/query/voice` (KB App API); optional `transcription` from Whisper.
    func sendVoiceRecording(
        sessionId: String,
        audioFileURL: URL,
        transcriptionHint: String,
        useKnowledgeBase: Bool
    ) async throws -> VoiceRecordingSendResult

    /// Assistant reply as SSE events (`activity` progress + `delta` text). Implementations add the user message before the first yield (stub); HTTP runs `POST …/messages` first, then yields assistant events.
    func streamTextMessage(
        sessionId: String,
        text: String,
        useKnowledgeBase: Bool
    ) async throws -> AsyncThrowingStream<AssistantStreamEvent, Error>

    /// Text + voice file: `POST …/messages/voice` (multipart + SSE). Saves audio and transcription on the server.
    func streamVoiceMessage(
        sessionId: String,
        audioFileURL: URL,
        text: String,
        useKnowledgeBase: Bool
    ) async throws -> AsyncThrowingStream<AssistantStreamEvent, Error>

    /// Text + multiple files/voice clips: `POST …/messages/compose` (multipart + SSE).
    func streamComposedMessage(
        sessionId: String,
        draft: ChatComposerDraft,
        useKnowledgeBase: Bool
    ) async throws -> AsyncThrowingStream<AssistantStreamEvent, Error>

    /// Structured UI button tap: `POST …/ui-events`.
    func sendUIEvent(
        sessionId: String,
        actionId: String,
        componentId: String,
        clientSchemaVersion: Int,
        values: [String: StructuredUIFormValue]?
    ) async throws -> KBUIEventResponse
}

extension ChatAPIClientProtocol {
    func sendUIEvent(
        sessionId: String,
        actionId: String,
        componentId: String,
        clientSchemaVersion: Int,
        values: [String: StructuredUIFormValue]? = nil
    ) async throws -> KBUIEventResponse {
        throw KnowledgeBaseAPIError.decodingFailed
    }
}
