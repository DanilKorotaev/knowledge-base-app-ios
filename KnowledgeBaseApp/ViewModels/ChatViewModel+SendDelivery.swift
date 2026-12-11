import Foundation

extension ChatViewModel {
    @discardableResult
    func sendStreamingText(
        _ text: String,
        optimisticContent: String,
        retryDraft: ChatComposerDraft
    ) async -> Bool {
        beginSendAttempt()
        let optimisticUser = KBMessage(
            id: "kb-optimistic-\(UUID().uuidString)",
            role: .user,
            content: optimisticContent,
            createdAt: Date()
        )
        do {
            messages.append(optimisticUser)
            markMessageDelivery(.sending, for: optimisticUser.id)
            assistantReplyPhase = .waiting
            cursorActivityLabel = nil
            scrollIntent = .scrollToBottom
            beginInFlightReply()

            let stream = try await client.streamTextMessage(
                sessionId: session.id,
                text: text,
                useKnowledgeBase: useKnowledgeBase
            )
            try await AssistantReplyStreamConsumer.consume(stream) { update in
                applyStreamUpdate(update)
            }
            await waitForStreamRevealAnimation()
            await reloadLatestWindow()
            clearOptimisticDeliveryStates()
            clearInFlightReply()
            assistantReplyPhase = .idle
            cursorActivityLabel = nil
            return true
        } catch {
            let partial = assistantReplyPhase.displayText
            if await handleResumableStreamInterruption(
                error,
                partialText: partial
            ) {
                // Keep disk draft until we know the server accepted the user turn.
                return userMessageAckedForCurrentSend
                    || serverAcceptedCurrentSend()
            }
            return await finishHardSendFailure(
                error: error,
                retryDraft: retryDraft,
                optimisticMessageId: optimisticUser.id,
                errorText: error.localizedDescription
            )
        }
    }

    @discardableResult
    func sendSingleAttachment(
        _ attachment: PendingAttachment,
        retryDraft: ChatComposerDraft
    ) async -> Bool {
        let scoped = attachment.localURL.startAccessingSecurityScopedResource()
        defer {
            if scoped {
                attachment.localURL.stopAccessingSecurityScopedResource()
            }
        }
        do {
            _ = try await client.sendAttachment(
                sessionId: session.id,
                fileURL: attachment.localURL,
                filename: attachment.filename,
                mimeType: attachment.mimeType,
                useKnowledgeBase: useKnowledgeBase
            )
            try? FileManager.default.removeItem(at: attachment.localURL)
            await reloadLatestWindow()
            return true
        } catch {
            return await finishHardSendFailure(
                error: error,
                retryDraft: retryDraft,
                optimisticMessageId: messages.last { $0.role == .user }?.id,
                errorText: error.localizedDescription
            )
        }
    }

    @discardableResult
    func sendSingleVoice(
        clip: PendingVoiceClip,
        text: String,
        retryDraft: ChatComposerDraft
    ) async -> Bool {
        beginSendAttempt()
        let optimisticUser = KBMessage(
            id: "kb-optimistic-\(UUID().uuidString)",
            role: .user,
            content: text,
            createdAt: Date()
        )
        do {
            messages.append(optimisticUser)
            markMessageDelivery(.sending, for: optimisticUser.id)
            assistantReplyPhase = .waiting
            cursorActivityLabel = nil
            scrollIntent = .scrollToBottom
            beginInFlightReply()

            let stream = try await client.streamVoiceMessage(
                sessionId: session.id,
                audioFileURL: clip.audioURL,
                text: text,
                useKnowledgeBase: useKnowledgeBase
            )
            try await AssistantReplyStreamConsumer.consume(stream) { update in
                applyStreamUpdate(update)
            }
            await waitForStreamRevealAnimation()
            await reloadLatestWindow()
            clearOptimisticDeliveryStates()
            clearInFlightReply()
            assistantReplyPhase = .idle
            cursorActivityLabel = nil
            PendingVoiceStore.deleteRecording(at: clip.audioURL)
            return true
        } catch {
            let partial = assistantReplyPhase.displayText
            if await handleResumableStreamInterruption(
                error,
                partialText: partial
            ) {
                return userMessageAckedForCurrentSend
                    || serverAcceptedCurrentSend()
            }
            return await finishHardSendFailure(
                error: error,
                retryDraft: retryDraft,
                optimisticMessageId: optimisticUser.id,
                errorText: VoicePipelineErrorMessage.forSend(error)
            )
        }
    }

    @discardableResult
    func sendComposedMessage(_ draft: ChatComposerDraft) async -> Bool {
        var scopedURLs: [URL] = []
        defer {
            for url in scopedURLs {
                url.stopAccessingSecurityScopedResource()
            }
        }

        for attachment in draft.attachments where attachment
            .localURL.startAccessingSecurityScopedResource() {
            scopedURLs.append(attachment.localURL)
        }

        beginSendAttempt()
        var draftForSend = draft
        let clientMessageId = draft.clientMessageId ?? UUID().uuidString
        draftForSend.clientMessageId = clientMessageId
        let optimisticUser = buildOptimisticMessage(from: draftForSend)
        do {
            messages.append(optimisticUser)
            markMessageDelivery(.sending, for: optimisticUser.id)
            assistantReplyPhase = .waiting
            cursorActivityLabel = nil
            scrollIntent = .scrollToBottom
            beginInFlightReply()

            let stream = try await client.streamComposedMessage(
                sessionId: session.id,
                draft: draftForSend,
                useKnowledgeBase: useKnowledgeBase
            )
            try await AssistantReplyStreamConsumer.consume(
                stream,
                onUserMessageAcked: { messageId, ackedClientId in
                    self.markUserMessageAcked(
                        serverMessageId: messageId,
                        optimisticId: optimisticUser.id,
                        clientMessageId: ackedClientId ?? clientMessageId
                    )
                },
                onUpdate: { update in
                    applyStreamUpdate(update)
                }
            )
            await finishSuccessfulComposedSend(draft)
            return true
        } catch {
            let partial = assistantReplyPhase.displayText
            if await handleResumableStreamInterruption(
                error,
                partialText: partial
            ) {
                return userMessageAckedForCurrentSend
                    || serverAcceptedCurrentSend()
            }
            return await finishHardSendFailure(
                error: error,
                retryDraft: draftForSend,
                optimisticMessageId: optimisticUser.id,
                errorText: VoicePipelineErrorMessage.forSend(error)
            )
        }
    }

    private func finishSuccessfulComposedSend(
        _ draft: ChatComposerDraft
    ) async {
        await waitForStreamRevealAnimation()
        await reloadLatestWindow()
        clearOptimisticDeliveryStates()
        clearInFlightReply()
        assistantReplyPhase = .idle
        cursorActivityLabel = nil
        for attachment in draft.attachments {
            try? FileManager.default.removeItem(at: attachment.localURL)
        }
        for clip in draft.voiceClips {
            PendingVoiceStore.deleteRecording(at: clip.audioURL)
        }
        ShareConversationIntentDonator
            .donate(sessionId: session.id, title: session.title)
    }

    /// Hard failure: keep composer empty, offer Retry on bubble; drop optimistic only if server already has a turn.
    @discardableResult
    private func finishHardSendFailure(
        error: Error,
        retryDraft: ChatComposerDraft,
        optimisticMessageId: String?,
        errorText: String
    ) async -> Bool {
        clearInFlightReply()
        assistantReplyPhase = .idle
        cursorActivityLabel = nil

        await reloadLatestWindow()

        if serverAcceptedCurrentSend(), messages.last?.role == .assistant {
            // User turn was accepted and a reply (including pipeline error) already exists.
            removeOptimisticMessages()
            clearSavedComposerDraft()
            if messages.last?.isPipelineErrorMessage == true {
                offerPipelineErrorRetryIfNeeded(errorText: errorText)
            } else {
                pendingSendRetry = nil
            }
            // Composer stays empty — no draft restore.
            return false
        }

        let anchorId = messages.last { $0.id.hasPrefix("kb-optimistic-") }?.id
            ?? optimisticMessageId
            ?? messages.last { $0.role == .user }?.id
        if let anchorId {
            markMessageDelivery(.failed, for: anchorId)
            pendingSendRetry = FailedSendRetry(
                kind: .draft(retryDraft),
                anchorMessageId: anchorId,
                errorDescription: errorText
            )
        } else {
            // Nothing visible to attach Retry to — last-resort restore so the user does not lose content.
            composerDraft = retryDraft
            scheduleComposerDraftSave()
            errorMessage = errorText
        }
        return false
    }

    func offerPipelineErrorRetryIfNeeded(errorText: String? = nil) {
        guard let assistant = messages.last,
            assistant.isPipelineErrorMessage else {
            return
        }
        guard let user = messages
            .last(where: { $0.role == .user }) else { return }
        let text = user.content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        pendingSendRetry = FailedSendRetry(
            kind: .text(text),
            anchorMessageId: assistant.id,
            errorDescription: errorText ?? assistant.content
        )
    }

    private func composedOptimisticPlaceholder(for draft: ChatComposerDraft)
        -> String {
        var parts: [String] = []
        if !draft.attachments.isEmpty {
            parts.append("📎 \(draft.attachments.count)")
        }
        if !draft.voiceClips.isEmpty {
            parts.append("🎤 \(draft.voiceClips.count)")
        }
        return parts.joined(separator: " ")
    }

    private func buildOptimisticMessage(from draft: ChatComposerDraft)
        -> KBMessage {
        var attachments: [KBAttachment] = []
        for item in draft.attachments {
            attachments.append(
                KBAttachment(
                    id: "optimistic-\(item.id)",
                    fileType: {
                        switch item.kind {
                        case .image: return "photo"
                        case .video: return "video"
                        case .file: return "document"
                        }
                    }(),
                    fileName: item.filename,
                    fileSize: item.fileSize.map(Int.init),
                    mimeType: item.mimeType,
                    downloadURL: item.localURL.absoluteString,
                    transcription: nil
                )
            )
        }
        for clip in draft.voiceClips {
            attachments.append(
                KBAttachment(
                    id: "optimistic-\(clip.id)",
                    fileType: "voice",
                    fileName: clip.audioURL.lastPathComponent,
                    fileSize: nil,
                    mimeType: "audio/mp4",
                    downloadURL: clip.audioURL.absoluteString,
                    transcription: clip.transcriptionSegment
                )
            )
        }
        let content = draft.trimmedText.isEmpty
            ? composedOptimisticPlaceholder(for: draft)
            : draft.text
        return KBMessage(
            id: "kb-optimistic-\(UUID().uuidString)",
            role: .user,
            content: content,
            createdAt: Date(),
            attachments: attachments.isEmpty ? nil : attachments,
            clientMessageId: draft.clientMessageId
        )
    }

    /// Clears in-memory composer UI when a send starts.
    /// Removes the restorable draft manifest so leave/reopen cannot refill the field;
    /// media files stay on disk until `clearSavedComposerDraft` / Retry cleanup.
    func detachComposerForSend() {
        composerDraftSaveTask?.cancel()
        composerDraft.clear()
        pendingVoiceCaptures = []
        syncTranscribingVoiceFlag()
        composerDraftStore.clearRestorableContent(sessionId: session.id)
        for deferredId in deferredComposerDraftCleanupIds {
            composerDraftStore.clearRestorableContent(sessionId: deferredId)
        }
    }

    func removeOptimisticMessages() {
        messages.removeAll { $0.id.hasPrefix("kb-optimistic-") }
        clearOptimisticDeliveryStates()
    }

    func clearSavedComposerDraft() {
        composerDraftSaveTask?.cancel()
        for clip in composerDraft.voiceClips {
            PendingVoiceStore.deleteRecording(at: clip.audioURL)
        }
        for capture in pendingVoiceCaptures {
            PendingVoiceStore.deleteRecording(at: capture.audioURL)
        }
        composerDraft.clear()
        pendingVoiceCaptures = []
        syncTranscribingVoiceFlag()
        for deferredId in deferredComposerDraftCleanupIds {
            composerDraftStore.clear(sessionId: deferredId)
        }
        deferredComposerDraftCleanupIds.removeAll()
        composerDraftStore.clear(sessionId: session.id)
    }

    func sendAttachment(
        fileURL: URL,
        filename: String,
        mimeType: String
    ) async {
        isSending = true
        errorMessage = nil
        scrollIntent = .none
        defer { isSending = false }
        let scoped = fileURL.startAccessingSecurityScopedResource()
        defer {
            if scoped {
                fileURL.stopAccessingSecurityScopedResource()
            }
        }
        do {
            _ = try await client.sendAttachment(
                sessionId: session.id,
                fileURL: fileURL,
                filename: filename,
                mimeType: mimeType,
                useKnowledgeBase: useKnowledgeBase
            )
            await reloadLatestWindow()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
