import SwiftUI

extension MainView {
    @ViewBuilder
    func sessionRow(_ session: KBSession) -> some View {
        // Programmatic push (not `NavigationLink(value:)`): List refresh / draft row
        // appearing or disappearing must not pop the open chat.
        Button {
            openSession(session)
        } label: {
            HStack(spacing: 8) {
                sessionRowLabel(session)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("session.row.\(session.id)")
        .listRowInsets(
            EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16)
        )
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            sessionLeadingSwipeActions(session)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            sessionTrailingSwipeActions(session)
        }
        .contextMenu {
            sessionContextMenu(session)
        }
    }

    @ViewBuilder
    private func sessionLeadingSwipeActions(_ session: KBSession) -> some View {
        if !session.isLocalDraft {
            if voiceRouting.isDefaultVoiceSession(session.id) {
                Button {
                    voiceRouting.clearDefaultVoiceSession()
                } label: {
                    Label("main.clear_default", systemImage: "mic.slash")
                }
                .tint(.gray)
            } else {
                Button {
                    beginSetVoiceDefault(session)
                } label: {
                    Label("main.voice_default", systemImage: "mic")
                }
                .tint(.blue)
            }
        }
    }

    @ViewBuilder
    private func sessionTrailingSwipeActions(_ session: KBSession)
        -> some View {
        if !session.isLocalDraft {
            if pinnedStore.isPinned(session.id) {
                Button {
                    unpinSession(session)
                } label: {
                    Label("common.unpin", systemImage: "pin.slash")
                }
                .tint(.orange)
            } else {
                Button {
                    pinSession(session)
                } label: {
                    Label("common.pin", systemImage: "pin")
                }
                .tint(.indigo)
            }
            Button {
                Task { await archiveSession(session) }
            } label: {
                Label("sessions.archive.action", systemImage: "archivebox")
            }
            .tint(.gray)
        }
        Button(role: .destructive) {
            sessionPendingDelete = session
        } label: {
            Label("common.delete", systemImage: "trash")
        }
    }

    @ViewBuilder
    private func sessionContextMenu(_ session: KBSession) -> some View {
        if !session.isLocalDraft {
            if pinnedStore.isPinned(session.id) {
                Button {
                    unpinSession(session)
                } label: {
                    Label("common.unpin", systemImage: "pin.slash")
                }
            } else {
                Button {
                    pinSession(session)
                } label: {
                    Label("common.pin", systemImage: "pin")
                }
            }
            if voiceRouting.isDefaultVoiceSession(session.id) {
                Button {
                    voiceRouting.clearDefaultVoiceSession()
                } label: {
                    Label("main.clear_voice_default", systemImage: "mic.slash")
                }
            } else {
                Button {
                    beginSetVoiceDefault(session)
                } label: {
                    Label("main.set_voice_default", systemImage: "mic")
                }
            }
            Button {
                beginRename(session)
            } label: {
                Label("common.rename", systemImage: "pencil")
            }
            Button {
                Task { await archiveSession(session) }
            } label: {
                Label("sessions.archive.action", systemImage: "archivebox")
            }
        }
        Button(role: .destructive) {
            sessionPendingDelete = session
        } label: {
            Label("common.delete", systemImage: "trash")
        }
    }

    private func sessionRowLabel(_ session: KBSession) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(session.title)
                    .font(.headline)
                    .foregroundStyle(Palette.Text.primary.color)
                if session.isLocalDraft {
                    Image(systemName: "pencil.and.outline")
                        .font(.caption)
                        .foregroundStyle(Palette.Text.secondary.color)
                        .accessibilityLabel(
                            Text("main.local_draft_fallback_title")
                        )
                }
                if pinnedStore.isPinned(session.id) {
                    Image(systemName: "pin.fill")
                        .font(.caption)
                        .foregroundStyle(Palette.Text.secondary.color)
                        .accessibilityLabel(Text("main.pinned_a11y"))
                }
                if voiceRouting.isDefaultVoiceSession(session.id) {
                    Image(systemName: "mic.fill")
                        .font(.caption)
                        .foregroundStyle(Palette.Text.secondary.color)
                        .accessibilityLabel(Text("main.default_for_voice_a11y"))
                }
            }
            if session.isLocalDraft {
                Text("main.local_draft_row_subtitle")
                    .font(.caption)
                    .foregroundStyle(Palette.Text.secondary.color)
            } else {
                Text(
                    L10n.format(
                        "main.messages_count_format",
                        session.messageCount,
                        SessionListDateFormatting.activityDay(
                            session.updatedAt ?? Date()
                        )
                    )
                )
                .font(.caption)
                .foregroundStyle(Palette.Text.secondary.color)
            }
        }
    }

    var displayedSessions: [KBSession] {
        if isSearchActive {
            let query = searchText
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let localMatches = buildLocalDraftSessions().filter { session in
                query.isEmpty || session.title
                    .localizedCaseInsensitiveContains(query)
            }
            return localMatches + (searchResults ?? [])
        }
        return sessions
    }

    func buildLocalDraftSessions() -> [KBSession] {
        ComposerDraftStore.shared.listNonEmptyLocalDrafts().map { summary in
            let preview = summary.draft.suggestedSessionTitle
            let title = preview.isEmpty
                ? L10n.string("main.local_draft_fallback_title")
                : preview
            let modeSession = KBSession(
                id: summary.sessionId,
                title: title,
                messageCount: 0,
                updatedAt: summary.updatedAt,
                useKnowledgeBase: true
            )
            return KBSession(
                id: summary.sessionId,
                title: title,
                messageCount: 0,
                updatedAt: summary.updatedAt,
                useKnowledgeBase: SessionKBModeStore.shared
                    .useKnowledgeBase(for: modeSession)
            )
        }
    }

    /// Prepend non-empty local drafts above server sessions (empty + → back stays invisible).
    @MainActor
    func sessionsWithLocalDrafts(_ serverSessions: [KBSession])
        -> [KBSession] {
        let locals = buildLocalDraftSessions()
        let servers = serverSessions.filter { !$0.isLocalDraft }
        return locals + applyPinnedOrder(to: servers)
    }

    @MainActor
    func refreshLocalDraftRows() {
        sessions = sessionsWithLocalDrafts(sessions)
    }

    @MainActor
    func runSearch(query: String) async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            searchResults = nil
            isSearching = false
            return
        }
        isSearching = true
        defer { isSearching = false }
        do {
            searchResults = try await apiClient.searchSessions(query: trimmed)
        } catch {
            loadError = error.localizedDescription
        }
    }

    @MainActor
    func handleAuthSessionDidChange() async {
        navigationPath = []
        searchText = ""
        searchResults = nil
        loadError = nil
        sessions = []
        sessionsSyncStatus = .idle
        await loadSessions(showFullScreenLoading: true)
    }

    @MainActor
    func loadSessions(showFullScreenLoading: Bool) async {
        if sessions.isEmpty, let cached
            = sessionCache.loadSessions(), !cached.isEmpty {
            sessions = sessionsWithLocalDrafts(cached)
        } else {
            refreshLocalDraftRows()
        }

        let hasLocalData = !sessions.isEmpty
        let refreshStarted = Date()
        if hasLocalData {
            withAnimation(.easeInOut(duration: 0.25)) {
                sessionsSyncStatus = .refreshing
            }
        } else if showFullScreenLoading {
            isLoading = true
        }

        loadError = nil
        let showBlockingLoader = showFullScreenLoading && !hasLocalData
        defer {
            if showBlockingLoader {
                isLoading = false
            }
        }

        guard NetworkPathMonitor.shared.isOnline else {
            await finishSessionsRefreshOffline(
                hadLocalData: hasLocalData,
                refreshStarted: refreshStarted
            )
            return
        }

        do {
            let fetched = try await apiClient.fetchSessions()
            await finishSessionsRefreshSuccess(
                fetched: fetched,
                hadLocalData: hasLocalData,
                refreshStarted: refreshStarted
            )
        } catch {
            await finishSessionsRefreshFailure(
                error: error,
                hadLocalData: hasLocalData,
                refreshStarted: refreshStarted
            )
        }
    }

    @MainActor
    private func applyPinnedOrder(to fetched: [KBSession]) -> [KBSession] {
        SessionListSorter.displayOrder(
            sessions: fetched.filter { !$0.isLocalDraft },
            pinnedIds: pinnedStore.loadOrderedIds()
        )
    }

    @MainActor
    private func pinSession(_ session: KBSession) {
        guard !session.isLocalDraft else { return }
        pinnedStore.pin(sessionId: session.id)
        sessions = sessionsWithLocalDrafts(sessions)
    }

    @MainActor
    private func unpinSession(_ session: KBSession) {
        guard !session.isLocalDraft else { return }
        pinnedStore.unpin(sessionId: session.id)
        sessions = sessionsWithLocalDrafts(sessions)
    }

    /// Push an empty draft chat; server session is created on first send.
    func openLocalDraftChat() {
        openSession(KBSession.makeLocalDraft(useKnowledgeBase: true))
    }

    func openSession(_ session: KBSession) {
        ChatOpenLogger.sessionRowTapped(sessionId: session.id)
        navigationPath.append(ChatRoute.push(session))
    }

    /// After draft promote: keep the same `navigationID` so `ChatView` is not destroyed.
    @MainActor
    func remapNavigationPathAfterDraftPromote(
        fromDraftId: String,
        toSessionId: String
    ) {
        let remapped = ChatNavigationPath.remapPromotedDraft(
            path: &navigationPath,
            fromDraftId: fromDraftId,
            toSessionId: toSessionId
        )
        if remapped {
            ChatOpenLogger.navigationPromoteRemapped(
                fromDraftId: fromDraftId,
                toSessionId: toSessionId,
                pathCount: navigationPath.count
            )
        } else {
            ChatOpenLogger.navigationPromoteRemapSkipped(
                fromDraftId: fromDraftId,
                toSessionId: toSessionId,
                pathCount: navigationPath.count
            )
        }
    }

    @MainActor
    func openSessionFromDeepLink(sessionId: String) async {
        selectedTab = .sessions
        if let existing = sessions.first(where: { $0.id == sessionId }) {
            navigationPath = [ChatRoute.push(existing)]
            return
        }
        await loadSessions(showFullScreenLoading: false)
        if let found = sessions.first(where: { $0.id == sessionId }) {
            navigationPath = [ChatRoute.push(found)]
            return
        }
        if let found = searchResults?.first(where: { $0.id == sessionId }) {
            navigationPath = [ChatRoute.push(found)]
        }
    }

    /// Widget / Watch `knowledgebase://record`: open the voice-default (or newest) chat so recording happens in composer.
    @MainActor
    func openVoiceTargetSessionFromDeepLink() async {
        selectedTab = .sessions
        if sessions.isEmpty {
            await loadSessions(showFullScreenLoading: false)
        }
        guard let session = voiceRouting
            .resolveVoiceTargetSession(in: sessions) ?? sessions.first else {
            return
        }
        navigationPath = [ChatRoute.push(session)]
    }

    @MainActor
    private func beginSetVoiceDefault(_ session: KBSession) {
        selectedVoiceDefaultTTL = .oneHour
        sessionPendingVoiceDefault = session
    }

    @MainActor
    private func beginRename(_ session: KBSession) {
        sessionPendingRename = session
        renameTitle = session.title
        showRenameSheet = true
    }

    @MainActor
    func saveRenameAndDismiss() async {
        guard let session = sessionPendingRename else { return }
        let trimmed = renameTitle
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        showRenameSheet = false
        sessionPendingRename = nil

        do {
            _ = try await apiClient
                .updateSession(id: session.id, title: trimmed)
            renameTitle = ""
            if isSearchActive {
                await runSearch(query: searchText)
            } else {
                await loadSessions(showFullScreenLoading: false)
            }
        } catch {
            sessionActionError = error.localizedDescription
        }
    }

    @MainActor
    private func archiveSession(_ session: KBSession) async {
        voiceRouting.handleDeletedSession(session.id)
        pinnedStore.remove(sessionId: session.id)

        let previousSessions = sessions
        let previousSearch = searchResults

        if isSearchActive {
            searchResults?.removeAll { $0.id == session.id }
        } else {
            sessions.removeAll { $0.id == session.id }
        }

        do {
            _ = try await apiClient.archiveSession(id: session.id)
            if isSearchActive {
                await runSearch(query: searchText)
            } else {
                await loadSessions(showFullScreenLoading: false)
            }
        } catch {
            sessions = previousSessions
            searchResults = previousSearch
            sessionActionError = error.localizedDescription
        }
    }

    @MainActor
    func deleteSessionConfirmed(_ session: KBSession) async {
        sessionPendingDelete = nil

        if session.isLocalDraft {
            ComposerDraftStore.shared.clear(sessionId: session.id)
            SessionKBModeStore.shared.remove(sessionId: session.id)
            sessions.removeAll { $0.id == session.id }
            return
        }

        voiceRouting.handleDeletedSession(session.id)
        pinnedStore.remove(sessionId: session.id)
        SessionKBModeStore.shared.remove(sessionId: session.id)
        sessionCache.removeSession(id: session.id)

        let previousSessions = sessions
        let previousSearch = searchResults

        if isSearchActive {
            searchResults?.removeAll { $0.id == session.id }
        } else {
            sessions.removeAll { $0.id == session.id }
        }

        do {
            try await apiClient.deleteSession(id: session.id)
            if isSearchActive {
                await runSearch(query: searchText)
            } else {
                await loadSessions(showFullScreenLoading: false)
            }
        } catch {
            sessions = previousSessions
            searchResults = previousSearch
            sessionActionError = error.localizedDescription
        }
    }
}
