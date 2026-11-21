import Foundation

extension ChatViewModel {
    func acknowledgeScrollIntent() {
        scrollIntent = .none
    }

    /// Called when the streaming bubble finishes its typewriter reveal in `finalizing`.
    func completeStreamRevealAnimation() {
        streamRevealContinuation?.resume()
        streamRevealContinuation = nil
    }

    func waitForStreamRevealAnimation() async {
        guard case .finalizing(let text) = assistantReplyPhase,
            !text.isEmpty else { return }
        let timeoutMs = min(30_000, max(800, text.count * 28))

        await withTaskGroup(of: Void.self) { group in
            group.addTask { @MainActor in
                await withCheckedContinuation { continuation in
                    self.streamRevealContinuation = continuation
                }
            }
            group.addTask {
                try? await Task.sleep(for: .milliseconds(timeoutMs))
                await MainActor.run {
                    self.completeStreamRevealAnimation()
                }
            }
            _ = await group.next()
            group.cancelAll()
        }
    }

    /// Applies streaming phase from voice send (`AssistantReplyPhaseNotification`).
    func applyExternalAssistantPhase(
        _ phase: AssistantReplyPhase,
        activityLabel: String? = nil
    ) {
        assistantReplyPhase = phase
        if let activityLabel {
            cursorActivityLabel = activityLabel
        } else if !phase.showsPendingSpinner {
            cursorActivityLabel = nil
        }
        if phase.showsPlaceholder {
            scrollIntent = .scrollToBottom
        }
    }

    func applyStreamUpdate(_ update: AssistantReplyStreamUpdate) {
        assistantReplyPhase = update.phase
        cursorActivityLabel = update.activityLabel
        scrollIntent = .scrollToBottom
        let partial = update.phase.displayText
        if !partial.isEmpty {
            inFlightReplyStore
                .updatePartial(sessionId: session.id, text: partial)
        }
    }

    func beginInFlightReply() {
        inFlightReplyStore.save(
            InFlightReplyState(
                sessionId: session.id,
                startedAt: Date(),
                partialText: nil
            )
        )
    }

    /// Snapshot current streaming text before the process may be suspended.
    func persistInFlightReplySnapshot() {
        guard assistantReplyPhase.showsPlaceholder
            || looksAwaitingAssistantReply else { return }
        let partial = assistantReplyPhase.displayText
            .trimmingCharacters(in: .whitespacesAndNewlines)
        inFlightReplyStore.save(
            InFlightReplyState(
                sessionId: session.id,
                startedAt: inFlightReplyStore.load(sessionId: session.id)?
                    .startedAt ?? Date(),
                partialText: partial.isEmpty ? nil : partial
            )
        )
    }

    func clearInFlightReply() {
        inFlightReplyStore.clear(sessionId: session.id)
    }

    func restoreInFlightReplyUIIfNeeded() {
        guard let state = inFlightReplyStore
            .load(sessionId: session.id) else { return }
        if !messages.isEmpty, !looksAwaitingAssistantReply {
            clearInFlightReply()
            return
        }
        if let partial = state.partialText?
            .trimmingCharacters(in: .whitespacesAndNewlines),
            !partial.isEmpty {
            assistantReplyPhase = .streaming(text: partial)
        } else {
            assistantReplyPhase = .waiting
        }
        scrollIntent = .scrollToBottom
    }

    /// SSE drop while the server may still finish — keep waiting UI, poll, no error alert.
    @discardableResult
    func handleResumableStreamInterruption(
        _ error: Error,
        partialText: String
    ) async -> Bool {
        guard StreamInterruptionClassifier
            .isResumable(error) else { return false }
        errorMessage = nil
        let trimmed = partialText
            .trimmingCharacters(in: .whitespacesAndNewlines)
        inFlightReplyStore.save(
            InFlightReplyState(
                sessionId: session.id,
                startedAt: Date(),
                partialText: trimmed.isEmpty ? nil : trimmed
            )
        )
        assistantReplyPhase = trimmed.isEmpty
            ? .waiting : .streaming(text: trimmed)
        cursorActivityLabel = nil
        scrollIntent = .scrollToBottom
        // Poll in the background so `isSending` can clear and the composer stays usable.
        Task { await self.resumeAwaitingReplyIfNeeded(allowWhileSending: true) }
        return true
    }

    func reloadLatestWindow() async {
        let limit = normalizedFetchLimit(messages.count + 2)
        syncStatus = messages.isEmpty ? .idle : .refreshing
        do {
            let page = try await client.fetchMessagesPage(
                sessionId: session.id,
                limit: limit,
                beforeMessageId: nil
            )
            apply(page: page, requestedLimit: limit, kind: "reloadLatest")
            scrollIntent = .scrollToBottom
            if messages.last?.role == .assistant {
                clearInFlightReply()
                assistantReplyPhase = .idle
                cursorActivityLabel = nil
            } else if inFlightReplyStore.load(sessionId: session.id) != nil,
                looksAwaitingAssistantReply {
                restoreInFlightReplyUIIfNeeded()
            } else {
                assistantReplyPhase = .idle
            }
            syncStatus = .upToDate(
                lastSyncedAt: messageCache
                    .lastSyncedAt(sessionId: session.id) ?? Date()
            )
        } catch {
            if messages.isEmpty {
                errorMessage = error.localizedDescription
            }
            syncStatus = SyncNetworkError.failureStatus(
                error: error,
                lastSyncedAt: messageCache.lastSyncedAt(sessionId: session.id),
                isPathOnline: NetworkPathMonitor.shared.isOnline
            )
            ChatPaginationLogger
                .loadFailed("reloadLatest", error: error.localizedDescription)
        }
    }

    /// After SSE drops (background / leave chat), poll until the server persists the assistant reply.
    /// - Parameter allowWhileSending: call from stream `catch` while `isSending` is still true.
    @discardableResult
    func resumeAwaitingReplyIfNeeded(allowWhileSending: Bool = false) async
        -> Bool {
        guard !session.isLocalDraft else { return false }
        if isPollingForReply { return false }
        if isSending, !allowWhileSending { return false }
        let hasMarker = inFlightReplyStore.load(sessionId: session.id) != nil
        guard looksAwaitingAssistantReply else {
            if hasMarker { clearInFlightReply() }
            return false
        }
        // Orphan last-user (pipeline died, marker expired): do not spin forever.
        guard hasMarker || isRecentAwaitingUserMessage else {
            assistantReplyPhase = .idle
            return false
        }

        isPollingForReply = true
        if !assistantReplyPhase.showsPlaceholder {
            restoreInFlightReplyUIIfNeeded()
            if !assistantReplyPhase.showsPlaceholder {
                assistantReplyPhase = .waiting
            }
        }
        defer { isPollingForReply = false }

        await pollUntilAssistantReply()
        return true
    }

    private var looksAwaitingAssistantReply: Bool {
        messages.last?.role == .user
    }

    /// Share Send may not write an in-flight marker; still poll briefly for a fresh last user message.
    private var isRecentAwaitingUserMessage: Bool {
        guard let last = messages.last, last.role == .user,
            let createdAt = last.createdAt else { return false }
        return Date()
            .timeIntervalSince(createdAt) <= Self.orphanAwaitingGraceInterval
    }

    private static let orphanAwaitingGraceInterval: TimeInterval = 60 * 10

    private func pollUntilAssistantReply() async {
        let maxAttempts = max(1, replyPollMaxAttempts)
        let intervalNanoseconds = replyPollIntervalNanoseconds

        for attempt in 0..<maxAttempts {
            if attempt > 0, intervalNanoseconds > 0 {
                try? await Task.sleep(nanoseconds: intervalNanoseconds)
            }
            if Task.isCancelled { break }

            let limit = max(messages.count + 2, Self.pageSize)
            let normalizedLimit = normalizedFetchLimit(limit)
            do {
                let page = try await client.fetchMessagesPage(
                    sessionId: session.id,
                    limit: normalizedLimit,
                    beforeMessageId: nil
                )
                apply(
                    page: page,
                    requestedLimit: normalizedLimit,
                    kind: "pollReply"
                )
                if messages.last?.role == .assistant {
                    clearInFlightReply()
                    clearSavedComposerDraft()
                    scrollIntent = .scrollToBottom
                    return
                }
            } catch {
                ChatPaginationLogger
                    .loadFailed("pollReply", error: error.localizedDescription)
            }
        }
        // No assistant after a full poll cycle.
        // Keep in-flight only when we still have streamed partial (resume later within maxAge).
        // Otherwise clear — orphan user messages must not spin processing forever.
        cursorActivityLabel = nil
        let partial = inFlightReplyStore.load(sessionId: session.id)?
            .partialText?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if looksAwaitingAssistantReply, let partial, !partial.isEmpty {
            assistantReplyPhase = .streaming(text: partial)
            return
        }
        clearInFlightReply()
        assistantReplyPhase = .idle
    }
}
