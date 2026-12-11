import Foundation

/// Drives `ChatView` scroll without implicit `onChange` heuristics.
enum ChatScrollIntent: Equatable {
    case none
    case scrollToBottom
    case preserve(messageId: String)
}

@MainActor
@Observable
final class ChatViewModel {
    static let pageSize = 5
    static let maxMessagePageLimit = 100

    private(set) var session: KBSession
    var messages: [KBMessage] = []
    var composerDraft = ChatComposerDraft()
    private(set) var useKnowledgeBase: Bool
    var isLoading = false
    var isLoadingOlder = false
    var isSending = false
    var isSendingUIEvent = false
    /// Preference: agent may offer Interactive UI; latest panel is interactive when true.
    var structuredUIPreferenceEnabled = StructuredUIPreference.isEnabled

    /// Latest assistant message with a structured UI document (for in-flight / interactivity).
    var activeStructuredUIMessageId: String? {
        messages.last { $0.role == .assistant && $0.structuredUI != nil }?.id
    }

    func toggleStructuredUIPreference() {
        structuredUIPreferenceEnabled.toggle()
        StructuredUIPreference.isEnabled = structuredUIPreferenceEnabled
    }

    /// Promotes a local draft session after `POST /api/sessions` (needs `private(set)` writes).
    func promoteLocalDraft(from oldId: String, to created: KBSession) {
        session = created
        useKnowledgeBase = created.useKnowledgeBase
        sessionKBModeStore.remove(sessionId: oldId)
        sessionKBModeStore
            .save(sessionId: created.id, useKnowledgeBase: useKnowledgeBase)

        if let loaded = composerDraftStore.load(sessionId: oldId) {
            _ = composerDraftStore.save(
                sessionId: created.id,
                draft: loaded.draft,
                pendingVoiceCaptures: loaded.pendingVoiceCaptures
            )
            // Keep the old folder until send succeeds/fails cleanup — in-memory URLs
            // from before promote still point into `oldId/files/`.
            if !deferredComposerDraftCleanupIds.contains(oldId) {
                deferredComposerDraftCleanupIds.append(oldId)
            }
        }

        if let remapped = composerDraftStore.load(sessionId: created.id) {
            composerDraft = remapped.draft
            pendingVoiceCaptures = remapped.pendingVoiceCaptures
            syncTranscribingVoiceFlag()
        }

        if let inFlight = inFlightReplyStore.load(sessionId: oldId) {
            inFlightReplyStore.save(
                InFlightReplyState(
                    sessionId: created.id,
                    startedAt: inFlight.startedAt,
                    partialText: inFlight.partialText
                )
            )
            inFlightReplyStore.clear(sessionId: oldId)
        }

        NotificationCenter.default.post(
            name: .kbSessionThreadDidChange,
            object: nil,
            userInfo: [
                KBNotificationUserInfoKey.sessionId: created.id,
                KBNotificationUserInfoKey.previousSessionId: oldId
            ]
        )
    }

    /// Persist KB mode for this chat (draft stays local until first send).
    func setUseKnowledgeBase(_ enabled: Bool) {
        guard useKnowledgeBase != enabled else { return }
        useKnowledgeBase = enabled
        session = KBSession(
            id: session.id,
            title: session.title,
            messageCount: session.messageCount,
            updatedAt: session.updatedAt,
            useKnowledgeBase: enabled
        )
        sessionKBModeStore
            .save(sessionId: session.id, useKnowledgeBase: enabled)
    }

    /// Rename via API (or local-only for drafts). Updates `session` title on success.
    func renameSession(to title: String) async throws {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw KnowledgeBaseAPIError.invalidResponse(
                statusCode: 400,
                apiMessage: "Title cannot be empty"
            )
        }
        if session.isLocalDraft {
            applySessionTitle(trimmed)
            return
        }
        guard let sessionCreator else {
            throw KnowledgeBaseAPIError.invalidResponse(
                statusCode: 400,
                apiMessage: "Cannot rename session: missing session client"
            )
        }
        let updated = try await sessionCreator
            .updateSession(id: session.id, title: trimmed)
        session = updated
        NotificationCenter.default.post(
            name: .kbSessionThreadDidChange,
            object: nil,
            userInfo: [KBNotificationUserInfoKey.sessionId: updated.id]
        )
    }

    func applySessionTitle(_ title: String) {
        session = KBSession(
            id: session.id,
            title: title,
            messageCount: session.messageCount,
            updatedAt: session.updatedAt,
            useKnowledgeBase: useKnowledgeBase
        )
    }

    /// Creates a read-only public URL for the current (server) session.
    func createShareLink() async throws -> SessionShareLink {
        guard !session.isLocalDraft else {
            throw KnowledgeBaseAPIError.invalidResponse(
                statusCode: 400,
                apiMessage: "Send a message before sharing this chat"
            )
        }
        guard let sessionCreator else {
            throw KnowledgeBaseAPIError.invalidResponse(
                statusCode: 400,
                apiMessage: "Cannot share session: missing session client"
            )
        }
        return try await sessionCreator
            .createSessionShare(sessionId: session.id, ttlDays: nil)
    }
    var isTranscribingVoice = false
    var pendingVoiceCaptures: [PendingVoiceCapture] = []
    var errorMessage: String?
    /// Hard send failure / pipeline-error reply: Retry on bubble, composer stays empty.
    var pendingSendRetry: FailedSendRetry?
    /// Local delivery status for optimistic user bubbles (`sending` / `failed`).
    var messageDeliveryById: [String: MessageDeliveryState] = [:]
    var syncStatus: SyncStatus = .idle
    var totalCount = 0
    var hasMoreOlder = false
    var scrollIntent: ChatScrollIntent = .none
    /// In-flight assistant reply UI (spinner, streaming text, finalize).
    var assistantReplyPhase: AssistantReplyPhase = .idle
    /// Cursor tool progress label from SSE `activity` events (hidden after first text delta).
    var cursorActivityLabel: String?

    var streamRevealContinuation: CheckedContinuation<Void, Never>?
    var isPollingForReply = false
    /// Overridable in tests to avoid long background polls.
    var replyPollMaxAttempts = 150
    var replyPollIntervalNanoseconds: UInt64 = 2_000_000_000
    /// Last persisted message id before the current send (optimistic merge / hard-fail baseline).
    var preSendLastMessageId: String?
    /// True after SSE/JSON `user_message_acked` for the in-flight send.
    var userMessageAckedForCurrentSend = false

    let client: ChatAPIClientProtocol
    /// Required to promote a local draft on first send (`POST /api/sessions`).
    let sessionCreator: KnowledgeBaseAPIClientProtocol?
    let messageCache: MessageCacheStoreProtocol
    let composerDraftStore: ComposerDraftStoreProtocol
    let sessionKBModeStore: SessionKBModeStoreProtocol
    let inFlightReplyStore: InFlightReplyStoreProtocol
    var composerDraftSaveTask: Task<Void, Never>?
    /// Serializes draft → server promotion so concurrent sends create one session.
    var sessionPromotionTask: Task<KBSession, Error>?
    /// Draft-store session folders kept alive until send finishes (promote copies media
    /// under the new id but in-flight upload URLs may still point at the old folder).
    var deferredComposerDraftCleanupIds: [String] = []
    /// Ensures interrupted `.transcribing` captures resume at most once per VM lifetime.
    /// Must not run from `init`: SwiftUI re-evaluates `ChatView`/`State(initialValue:)` on
    /// parent re-renders and would otherwise spawn unbounded parallel `/voice/transcribe` calls.
    private var didResumeInterruptedTranscriptions = false
    /// Single-flight guard so the same capture id cannot hit the network twice on one VM.
    var inFlightTranscriptionIDs = Set<String>()

    /// Backward-compatible alias for tests and legacy call sites.
    var draft: String {
        get { composerDraft.text }
        set { composerDraft.text = newValue }
    }

    var canSendComposer: Bool {
        composerDraft.canSend
            && !isSending
            && !isTranscribingVoice
            && !hasBlockingPendingVoiceCapture
    }

    init(
        session: KBSession,
        client: ChatAPIClientProtocol,
        sessionCreator: KnowledgeBaseAPIClientProtocol? = nil,
        messageCache: MessageCacheStoreProtocol = FileOfflineCacheStore.shared,
        composerDraftStore: ComposerDraftStoreProtocol
            = ComposerDraftStore.shared,
        sessionKBModeStore: SessionKBModeStoreProtocol
            = SessionKBModeStore.shared,
        inFlightReplyStore: InFlightReplyStoreProtocol
            = InFlightReplyStore.shared
    ) {
        self.session = session
        self.client = client
        self.sessionCreator = sessionCreator
        self.messageCache = messageCache
        self.composerDraftStore = composerDraftStore
        self.sessionKBModeStore = sessionKBModeStore
        self.inFlightReplyStore = inFlightReplyStore
        self.useKnowledgeBase = sessionKBModeStore
            .useKnowledgeBase(for: session)
        // UI restore only — never resume network transcription from init (see flag above).
        restoreComposerDraftIfNeeded()
        restoreInFlightReplyUIIfNeeded()
    }
}

extension ChatViewModel {
    private var hasBlockingPendingVoiceCapture: Bool {
        pendingVoiceCaptures.contains {
            switch $0.state {
            case .transcribing, .failed:
                return true
            }
        }
    }

    func clearError() {
        errorMessage = nil
    }

    func startStructuredUIFlow() async {
        await sendStructuredUIEvent(
            actionId: "start",
            componentId: "bootstrap",
            values: nil
        )
    }

    func dismissStructuredUIFlow() async {
        await sendStructuredUIEvent(
            actionId: "dismiss",
            componentId: "toolbar_dismiss",
            values: nil
        )
    }

    func sendStructuredUIEvent(
        actionId: String,
        componentId: String,
        values: [String: StructuredUIFormValue]? = nil
    ) async {
        guard !isSendingUIEvent else { return }
        isSendingUIEvent = true
        errorMessage = nil
        scrollIntent = .scrollToBottom
        defer { isSendingUIEvent = false }
        do {
            let response = try await Self.performUIEvent(
                client: client,
                sessionId: session.id,
                actionId: actionId,
                componentId: componentId,
                values: values
            )
            applyUIEventResponse(response, actionId: actionId)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private static func performUIEvent(
        client: ChatAPIClientProtocol,
        sessionId: String,
        actionId: String,
        componentId: String,
        values: [String: StructuredUIFormValue]?
    ) async throws -> KBUIEventResponse {
        let schemaVersion = KBStructuredUIDocument.supportedSchemaVersion
        if let stub = client as? StubChatAPIClient {
            return try await stub.sendUIEvent(
                sessionId: sessionId,
                actionId: actionId,
                componentId: componentId,
                clientSchemaVersion: schemaVersion,
                values: values
            )
        }
        if let remote = client as? URLSessionKnowledgeBaseAPIClient {
            return try await remote.sendUIEvent(
                sessionId: sessionId,
                actionId: actionId,
                componentId: componentId,
                clientSchemaVersion: schemaVersion,
                values: values
            )
        }
        return try await client.sendUIEvent(
            sessionId: sessionId,
            actionId: actionId,
            componentId: componentId,
            clientSchemaVersion: schemaVersion,
            values: values
        )
    }

    private func applyUIEventResponse(
        _ response: KBUIEventResponse,
        actionId: String
    ) {
        let limit = normalizedFetchLimit(response.messages.count)
        let page = KBMessagesPage(
            messages: clamp(response.messages, to: limit),
            total: response.messages.count,
            hasMoreOlder: response.messages.count > limit
        )
        apply(page: page, requestedLimit: limit, kind: "uiEvent")
        scrollIntent = .scrollToBottom
        syncStatus = .upToDate(lastSyncedAt: Date())
    }

    func scheduleComposerDraftSave() {
        composerDraftSaveTask?.cancel()
        composerDraftSaveTask = Task {
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            persistComposerDraftNow()
        }
    }

    func persistComposerDraftNow() {
        composerDraftSaveTask?.cancel()
        guard shouldPersistComposerDraft else { return }
        if let normalized = composerDraftStore.save(
            sessionId: session.id,
            draft: composerDraft,
            pendingVoiceCaptures: pendingVoiceCaptures
        ) {
            composerDraft = normalized.draft
            pendingVoiceCaptures = normalized.pendingVoiceCaptures
            syncTranscribingVoiceFlag()
        }
    }

    private func restoreComposerDraftIfNeeded() {
        guard let loaded = composerDraftStore
            .load(sessionId: session.id) else { return }
        composerDraft = loaded.draft
        pendingVoiceCaptures = loaded.pendingVoiceCaptures
        syncTranscribingVoiceFlag()
    }

    /// Resumes stuck `.transcribing` captures after chat becomes active (`.task` → `load`).
    func resumeInterruptedTranscriptionsIfNeeded() {
        guard !didResumeInterruptedTranscriptions else { return }
        didResumeInterruptedTranscriptions = true
        let transcribingIDs = pendingVoiceCaptures
            .compactMap { capture -> String? in
                if case .transcribing = capture.state { return capture.id }
                return nil
            }
        for id in transcribingIDs {
            Task { await transcribePendingVoiceCapture(id: id) }
        }
    }

    private var shouldPersistComposerDraft: Bool {
        !isSending && !assistantReplyPhase
            .showsPlaceholder && !isPollingForReply
    }

    func reportError(_ message: String) {
        errorMessage = message
    }
}
