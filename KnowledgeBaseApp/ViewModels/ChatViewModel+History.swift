import Foundation
import SwiftUI

extension ChatViewModel {
    func load() async {
        resumeInterruptedTranscriptionsIfNeeded()
        if session.isLocalDraft {
            isLoading = false
            syncStatus = .idle
            messages = []
            totalCount = 0
            hasMoreOlder = false
            return
        }
        // Promote mid-send flips `session.id` and re-triggers `.task(id:)`. Skip the
        // empty-server refresh so we do not race the in-flight first message upload.
        if isSending {
            return
        }

        let loadStarted = CFAbsoluteTimeGetCurrent()
        if messages.isEmpty {
            isLoading = true
        }
        let cacheStarted = CFAbsoluteTimeGetCurrent()
        await bootstrapFromCacheIfNeeded()
        if !messages.isEmpty {
            let cacheMs
                = Int((CFAbsoluteTimeGetCurrent() - cacheStarted) * 1_000)
            ChatOpenLogger.cacheBootstrapFinished(
                sessionId: session.id,
                messageCount: messages.count,
                milliseconds: cacheMs
            )
        }
        restoreInFlightReplyUIIfNeeded()
        let hadCachedMessages = !messages.isEmpty
        if hadCachedMessages {
            isLoading = false
            syncStatus = .refreshing
        }
        errorMessage = nil
        scrollIntent = .none
        ChatPaginationLogger.initialLoadStarted(sessionId: session.id)
        defer { isLoading = false }
        await refreshFromNetwork(
            hadLocalData: hadCachedMessages,
            kind: "initial"
        )
        let loadMs = Int((CFAbsoluteTimeGetCurrent() - loadStarted) * 1_000)
        ChatOpenLogger.networkLoadFinished(
            sessionId: session.id,
            messageCount: messages.count,
            milliseconds: loadMs
        )
        restoreInFlightReplyUIIfNeeded()
        await resumeAwaitingReplyIfNeeded(allowWhileSending: false)
    }

    /// Background refresh (pull-to-refresh, app became active).
    func refresh() async {
        guard !session.isLocalDraft else { return }
        let hadLocalData = !messages.isEmpty
        if hadLocalData {
            syncStatus = .refreshing
        }
        await refreshFromNetwork(hadLocalData: hadLocalData, kind: "refresh")
    }

    private func refreshFromNetwork(hadLocalData: Bool, kind: String) async {
        let refreshStarted = Date()
        guard NetworkPathMonitor.shared.isOnline else {
            if hadLocalData {
                await SyncRefreshPresentation
                    .ensureMinimumDwell(since: refreshStarted)
                withAnimation(.easeInOut(duration: 0.35)) {
                    syncStatus = .offline(
                        lastSyncedAt: messageCache
                            .lastSyncedAt(sessionId: session.id)
                    )
                }
                ChatPaginationLogger.loadSkippedOffline(kind)
            } else {
                errorMessage = L10n.string("network.no_connection")
                syncStatus = .offline(lastSyncedAt: nil)
                ChatPaginationLogger.loadSkippedOffline(kind)
            }
            return
        }

        do {
            let limit
                = refreshFetchLimit(kind: kind, hadLocalData: hadLocalData)
            let page = try await client.fetchMessagesPage(
                sessionId: session.id,
                limit: limit,
                beforeMessageId: nil
            )
            apply(
                page: page,
                requestedLimit: limit,
                kind: kind == "initial" ? "initial" : "reloadLatest"
            )
            if hadLocalData {
                await SyncRefreshPresentation
                    .ensureMinimumDwell(since: refreshStarted)
            }
            withAnimation(.easeInOut(duration: 0.35)) {
                syncStatus = .upToDate(
                    lastSyncedAt: messageCache
                        .lastSyncedAt(sessionId: session.id) ?? Date()
                )
            }
        } catch {
            let lastSynced = messageCache.lastSyncedAt(sessionId: session.id)
            let next = SyncNetworkError.failureStatus(
                error: error,
                lastSyncedAt: hadLocalData ? lastSynced : nil,
                isPathOnline: NetworkPathMonitor.shared.isOnline
            )
            if hadLocalData {
                await SyncRefreshPresentation
                    .ensureMinimumDwell(since: refreshStarted)
                withAnimation(.easeInOut(duration: 0.35)) {
                    syncStatus = next
                }
            } else {
                if case .offline = next {
                    errorMessage = L10n.string("network.no_connection")
                } else {
                    errorMessage = SyncNetworkError
                        .userFacingFailureMessage(for: error)
                }
                syncStatus = next
            }
            ChatPaginationLogger
                .loadFailed(kind, error: error.localizedDescription)
        }
    }

    private func bootstrapFromCacheIfNeeded() async {
        guard messages.isEmpty else { return }
        let sessionId = session.id
        let cache = messageCache
        let cached = await Task.detached(priority: .userInitiated) {
            cache.loadWindow(sessionId: sessionId)
        }.value
        guard let cached, !cached.messages.isEmpty else { return }
        apply(
            page: cached,
            requestedLimit: cached.messages.count,
            kind: "cache"
        )
    }

    private func refreshFetchLimit(kind: String, hadLocalData: Bool) -> Int {
        if kind == "initial", hadLocalData {
            return normalizedFetchLimit(messages.count + 2)
        }
        if kind == "initial" {
            return Self.pageSize
        }
        return normalizedFetchLimit(messages.count + 2)
    }

    func loadOlder() async {
        if !hasMoreOlder {
            ChatPaginationLogger
                .requestBlocked(
                    "hasMoreOlder=false",
                    context: "viewModel.loadOlder"
                )
            return
        }
        if isLoadingOlder {
            ChatPaginationLogger
                .requestBlocked(
                    "isLoadingOlder=true",
                    context: "viewModel.loadOlder"
                )
            return
        }
        if isLoading {
            ChatPaginationLogger.requestBlocked(
                "isLoading=true",
                context: "viewModel.loadOlder"
            )
            return
        }
        guard let anchorId = messages.first?.id else {
            ChatPaginationLogger
                .requestBlocked(
                    "messages.first=nil",
                    context: "viewModel.loadOlder"
                )
            return
        }
        guard NetworkPathMonitor.shared.isOnline else {
            if loadOlderFromCacheIfPossible() {
                return
            }
            syncStatus = .offline(
                lastSyncedAt: messageCache.lastSyncedAt(sessionId: session.id)
            )
            ChatPaginationLogger.loadSkippedOffline("older")
            return
        }
        isLoadingOlder = true
        defer { isLoadingOlder = false }
        do {
            let page = try await client.fetchMessagesPage(
                sessionId: session.id,
                limit: Self.pageSize,
                beforeMessageId: anchorId
            )
            guard !page.messages.isEmpty else {
                hasMoreOlder = false
                ChatPaginationLogger
                    .requestBlocked("empty page from "
                        + "API", context: "viewModel.loadOlder")
                return
            }
            let older = clamp(page.messages, to: Self.pageSize)
            messages = older + messages
            totalCount = page.total
            hasMoreOlder = page.hasMoreOlder
            scrollIntent = .preserve(messageId: anchorId)
            persistMessageWindow()
            logOlderPageApplied(page)
        } catch {
            handleLoadOlderFailure(error)
        }
    }

    private func logOlderPageApplied(_ page: KBMessagesPage) {
        ChatPaginationLogger.pageApplied(
            kind: "older",
            messageIds: page.messages.map(\.id),
            total: page.total,
            hasMoreOlder: page.hasMoreOlder,
            windowCount: messages.count
        )
    }

    private func handleLoadOlderFailure(_ error: Error) {
        if SyncNetworkError.isOffline(error)
            || !NetworkPathMonitor.shared.isOnline {
            syncStatus = .offline(
                lastSyncedAt: messageCache
                    .lastSyncedAt(sessionId: session.id)
            )
            ChatPaginationLogger.loadSkippedOffline("older")
        } else {
            errorMessage = error.localizedDescription
            ChatPaginationLogger
                .loadFailed("older", error: error.localizedDescription)
        }
    }

    func apply(page: KBMessagesPage, requestedLimit: Int, kind: String) {
        let nextMessages: [KBMessage]
        if kind == "cache" {
            nextMessages = page.messages
        } else if messages.isEmpty {
            nextMessages = clamp(page.messages, to: requestedLimit)
        } else {
            nextMessages = mergeOlderLoadedMessages(with: page.messages)
        }
        messages = nextMessages
        totalCount = page.total
        let hasOlderByCount = page.total > messages.count
        hasMoreOlder = page.hasMoreOlder || hasOlderByCount
        if kind != "cache" {
            reconcileAssistantReplyPhaseAfterServerSync()
            persistMessageWindow()
        }
        ChatPaginationLogger.pageApplied(
            kind: kind,
            messageIds: messages.map(\.id),
            total: page.total,
            hasMoreOlder: hasMoreOlder,
            windowCount: messages.count
        )
    }

    /// Server pages replace optimistic bubbles; once assistant is persisted, hide the SSE placeholder.
    private func reconcileAssistantReplyPhaseAfterServerSync() {
        guard messages.last?.role == .assistant else { return }
        clearInFlightReply()
        assistantReplyPhase = .idle
        cursorActivityLabel = nil
    }

    @discardableResult
    private func loadOlderFromCacheIfPossible() -> Bool {
        guard let cached = messageCache.loadWindow(sessionId: session.id),
              let anchorId = messages.first?.id,
              let anchorIndex = cached.messages
                  .firstIndex(where: { $0.id == anchorId }),
              anchorIndex > 0 else {
            return false
        }

        let older = Array(cached.messages[..<anchorIndex])
        messages = older + messages
        totalCount = cached.total
        hasMoreOlder = messages.first?.id != cached.messages.first?.id
            || cached.hasMoreOlder
        scrollIntent = .preserve(messageId: anchorId)
        ChatPaginationLogger.pageApplied(
            kind: "older-cache",
            messageIds: older.map(\.id),
            total: cached.total,
            hasMoreOlder: hasMoreOlder,
            windowCount: messages.count
        )
        return true
    }

    private func mergeOlderLoadedMessages(with fetched: [KBMessage])
        -> [KBMessage] {
        let fetchedIds = Set(fetched.map(\.id))
        let olderLoaded = messages.filter { message in
            if message.id.hasPrefix("kb-optimistic-") {
                return !serverAcknowledgesOptimistic(message, in: fetched)
            }
            return !fetchedIds.contains(message.id)
        }
        return olderLoaded + fetched
    }

    /// Drop optimistic only when the server page contains *this* send's user turn — not any historical user.
    private func serverAcknowledgesOptimistic(
        _ optimistic: KBMessage,
        in fetched: [KBMessage]
    ) -> Bool {
        if let clientId = optimistic.clientMessageId,
           fetched.contains(where: {
               $0.role == .user && $0.clientMessageId == clientId
           }) {
            return true
        }
        if fetched.contains(where: { $0.id == optimistic.id }) {
            return true
        }
        let baseline = preSendLastMessageId
        return fetched.contains { message in
            guard message.role == .user else { return false }
            guard let baseline else {
                return message.content == optimistic.content
            }
            if let messageId = Int(message.id), let baselineId = Int(baseline) {
                return messageId > baselineId
            }
            return message.id != baseline
        }
    }

    private func mergedMessagesForPersistence(_ inMemory: [KBMessage])
        -> [KBMessage] {
        guard let cached = messageCache.loadWindow(sessionId: session.id) else {
            return inMemory
        }
        var byId = Dictionary(
            uniqueKeysWithValues: cached.messages.map { ($0.id, $0) }
        )
        for message in inMemory {
            byId[message.id] = message
        }
        return byId.values.sorted { lhs, rhs in
            let left = lhs.createdAt ?? .distantPast
            let right = rhs.createdAt ?? .distantPast
            if left == right { return lhs.id < rhs.id }
            return left < right
        }
    }

    private func persistMessageWindow() {
        let merged = mergedMessagesForPersistence(messages)
        messages = merged
        messageCache.saveWindow(
            sessionId: session.id,
            page: KBMessagesPage(
                messages: merged,
                total: totalCount,
                hasMoreOlder: hasMoreOlder
            )
        )
    }

    func clamp(_ list: [KBMessage], to limit: Int) -> [KBMessage] {
        guard list.count > limit else { return list }
        return Array(list.suffix(limit))
    }

    func normalizedFetchLimit(_ raw: Int) -> Int {
        min(max(raw, Self.pageSize), Self.maxMessagePageLimit)
    }
}
