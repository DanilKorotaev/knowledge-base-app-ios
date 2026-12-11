import Foundation

extension ChatViewModel {
    func send() async {
        await sendComposed()
    }

    func sendComposed() async {
        let preliminaryRoute = ChatComposerSendPlanner.route(for: composerDraft)
        if case .unsupported(let message) = preliminaryRoute {
            errorMessage = message
            return
        }

        isSending = true
        errorMessage = nil
        pendingSendRetry = nil
        scrollIntent = .none
        defer { isSending = false }

        // Snapshot before detach — needed for Retry without stuffing the composer.
        let sendSnapshot = composerDraft

        do {
            try await ensureServerSessionIfNeeded(using: sendSnapshot)
        } catch {
            errorMessage = error.localizedDescription
            return
        }

        // After draft→server promote, media may live under the new session draft folder.
        // Rebuild the route from remapped URLs so upload does not read deleted `draft:` paths.
        let resolvedSnapshot
            = remappedComposerDraftForCurrentSession(sendSnapshot)
        let route = ChatComposerSendPlanner.route(for: resolvedSnapshot)
        if case .unsupported(let message) = route {
            errorMessage = message
            return
        }

        // Clear composer immediately so voice/photo chips do not linger while the
        // assistant reply streams (including after backgrounding the app).
        detachComposerForSend()

        let succeeded: Bool
        switch route {
        case .unsupported:
            return
        case .textOnly(let text):
            succeeded = await sendStreamingText(
                text,
                optimisticContent: text,
                retryDraft: ChatComposerDraft(text: text)
            )
        case .singleAttachment(let attachment):
            succeeded = await sendSingleAttachment(
                attachment,
                retryDraft: resolvedSnapshot
            )
        case let .singleVoice(clip, text):
            succeeded = await sendSingleVoice(
                clip: clip,
                text: text,
                retryDraft: resolvedSnapshot
            )
        case .compose(let draft):
            succeeded = await sendComposedMessage(draft)
        }

        if succeeded {
            clearSavedComposerDraft()
            offerPipelineErrorRetryIfNeeded()
        }
    }

    /// Creates the server session on first send for local drafts; no-op otherwise.
    func ensureServerSessionIfNeeded(
        using draft: ChatComposerDraft? = nil
    ) async throws {
        guard session.isLocalDraft else { return }

        if let existing = sessionPromotionTask {
            _ = try await existing.value
            return
        }

        let snapshot = draft ?? composerDraft
        let creator = sessionCreator
        let useKB = useKnowledgeBase
        let oldId = session.id
        let title = Self.suggestedTitle(from: snapshot)

        let task = Task<KBSession, Error> { @MainActor in
            guard let creator else {
                throw KnowledgeBaseAPIError.invalidResponse(
                    statusCode: 400,
                    apiMessage: "Cannot create session: missing session client"
                )
            }
            let created = try await creator
                .createSession(title: title, useKnowledgeBase: useKB)
            self.promoteLocalDraft(from: oldId, to: created)
            return created
        }
        sessionPromotionTask = task

        do {
            _ = try await task.value
            sessionPromotionTask = nil
        } catch {
            sessionPromotionTask = nil
            throw error
        }
    }

    /// Prefer media paths already copied into the current session's draft store.
    private func remappedComposerDraftForCurrentSession(
        _ snapshot: ChatComposerDraft
    )
        -> ChatComposerDraft {
        guard let stored
            = composerDraftStore.load(sessionId: session.id)?.draft else {
            return snapshot
        }
        var result = snapshot
        let voiceById = Dictionary(
            uniqueKeysWithValues: stored.voiceClips.map { ($0.id, $0) }
        )
        result.voiceClips = snapshot.voiceClips.map { voiceById[$0.id] ?? $0 }
        let attachmentById = Dictionary(
            uniqueKeysWithValues: stored.attachments.map { ($0.id, $0) }
        )
        result.attachments = snapshot.attachments
            .map { attachmentById[$0.id] ?? $0 }
        return result
    }

    private static func suggestedTitle(from draft: ChatComposerDraft)
        -> String {
        draft.suggestedSessionTitle
    }

    func shouldShowSendRetry(for message: KBMessage) -> Bool {
        pendingSendRetry?.anchorMessageId == message.id
    }

    func retryFailedSend() async {
        guard let retry = pendingSendRetry else { return }
        pendingSendRetry = nil
        errorMessage = nil

        switch retry.kind {
        case .draft(let draft):
            await resendFailedDraft(draft)
        case .text(let text):
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            isSending = true
            defer { isSending = false }
            do {
                try await ensureServerSessionIfNeeded(
                    using: ChatComposerDraft(text: trimmed)
                )
            } catch {
                errorMessage = error.localizedDescription
                return
            }
            let ok = await sendStreamingText(
                trimmed,
                optimisticContent: trimmed,
                retryDraft: ChatComposerDraft(text: trimmed)
            )
            if ok {
                clearSavedComposerDraft()
                offerPipelineErrorRetryIfNeeded()
            }
        }
    }

    func beginSendAttempt() {
        preSendLastMessageId = messages
            .last { !$0.id.hasPrefix("kb-optimistic-") }?.id
        userMessageAckedForCurrentSend = false
    }

    func markUserMessageAcked(
        serverMessageId: String,
        optimisticId: String,
        clientMessageId: String?
    ) {
        userMessageAckedForCurrentSend = true
        if let index = messages.firstIndex(where: { $0.id == optimisticId }) {
            let old = messages[index]
            messages[index] = KBMessage(
                id: serverMessageId,
                role: old.role,
                content: old.content,
                createdAt: old.createdAt,
                attachments: old.attachments,
                contentFormat: old.contentFormat,
                transcription: old.transcription,
                relatedChangedFiles: old.relatedChangedFiles,
                relatedChangedFilesSource: old.relatedChangedFilesSource,
                structuredUI: old.structuredUI,
                clientMessageId: clientMessageId ?? old.clientMessageId
            )
        }
        clearMessageDelivery(for: optimisticId)
        clearSavedComposerDraft()
    }

    func deliveryState(for messageId: String) -> MessageDeliveryState? {
        messageDeliveryById[messageId]
    }

    func markMessageDelivery(
        _ state: MessageDeliveryState,
        for messageId: String
    ) {
        messageDeliveryById[messageId] = state
    }

    func clearMessageDelivery(for messageId: String) {
        messageDeliveryById.removeValue(forKey: messageId)
    }

    func clearOptimisticDeliveryStates() {
        let optimisticIds = messageDeliveryById.keys.filter {
            $0.hasPrefix("kb-optimistic-")
        }
        for id in optimisticIds {
            messageDeliveryById.removeValue(forKey: id)
        }
    }

    func serverAcceptedCurrentSend() -> Bool {
        if userMessageAckedForCurrentSend { return true }
        let baseline = preSendLastMessageId
        return messages.contains { message in
            guard message.role == .user, !message.id
                .hasPrefix("kb-optimistic-") else { return false }
            guard let baseline else { return true }
            if let messageId = Int(message.id), let baselineId = Int(baseline) {
                return messageId > baselineId
            }
            return message.id != baseline
        }
    }

    private func resendFailedDraft(_ draft: ChatComposerDraft) async {
        do {
            try await ensureServerSessionIfNeeded(using: draft)
        } catch {
            errorMessage = error.localizedDescription
            return
        }
        let resolved = remappedComposerDraftForCurrentSession(draft)
        let route = ChatComposerSendPlanner.route(for: resolved)
        if case .unsupported(let message) = route {
            errorMessage = message
            return
        }

        isSending = true
        errorMessage = nil
        scrollIntent = .none
        defer { isSending = false }

        removeOptimisticMessages()

        let succeeded: Bool
        switch route {
        case .unsupported:
            return
        case .textOnly(let text):
            succeeded = await sendStreamingText(
                text,
                optimisticContent: text,
                retryDraft: ChatComposerDraft(text: text)
            )
        case .singleAttachment(let attachment):
            succeeded
                = await sendSingleAttachment(attachment, retryDraft: resolved)
        case let .singleVoice(clip, text):
            succeeded = await sendSingleVoice(
                clip: clip,
                text: text,
                retryDraft: resolved
            )
        case .compose(let composed):
            succeeded = await sendComposedMessage(composed)
        }

        if succeeded {
            clearSavedComposerDraft()
            offerPipelineErrorRetryIfNeeded()
        }
    }
}
