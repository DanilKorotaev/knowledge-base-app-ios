import SwiftUI

extension MainView {
    var mainListWithDebugChrome: some View {
        mainListWithVoiceChrome
            .onChange(of: navigationPath.count) { _, count in
                updateMainScreenDebugGesture(isOnMainList: count == 0)
            }
            .onChange(of: selectedTab) { _, tab in
                updateMainScreenDebugGesture(
                    isOnMainList: tab == .sessions && navigationPath.isEmpty
                )
            }
            .onDisappear {
                // Keep gesture available from Settings; only disable when this whole tab stack is gone.
            }
    }

    private var mainListWithVoiceChrome: some View {
        mainListWithSessionChrome
            .onChange(of: scenePhase) { _, newPhase in
                handleScenePhaseChange(newPhase)
            }
            .onAppear {
                configureMainListOnAppear()
            }
            .onChange(of: deepLinkVoiceRecording) { _, newValue in
                guard newValue else { return }
                Task { @MainActor in
                    await openVoiceTargetSessionFromDeepLink()
                    deepLinkVoiceRecording = false
                }
            }
            .onChange(of: deepLinkSessionId, initial: true) { _, newValue in
                openDeepLinkedSessionIfNeeded(newValue)
            }
            .sheet(item: $sessionPendingVoiceDefault) { session in
                DefaultVoiceSessionTTLSheet(
                    session: session,
                    selectedTTL: $selectedVoiceDefaultTTL,
                    onCancel: {
                        sessionPendingVoiceDefault = nil
                    },
                    onConfirm: {
                        voiceRouting.setDefaultVoiceSession(
                            session,
                            ttl: selectedVoiceDefaultTTL
                        )
                        sessionPendingVoiceDefault = nil
                    }
                )
            }
            .sheet(isPresented: postRecordReviewPresented) {
                postRecordReviewSheet
            }
            .alert(
                "main.recording_alert",
                isPresented: recordingErrorPresented
            ) {
                Button("common.ok", role: .cancel) {
                    voiceViewModel.clearError()
                }
            } message: {
                Text(voiceViewModel.errorMessage ?? "")
            }
    }

    private var mainListWithSessionChrome: some View {
        mainListBase
            .sheet(isPresented: $showNotifications) {
                notificationsSheet
            }
            .sheet(isPresented: $showRenameSheet) {
                RenameSessionSheet(
                    title: $renameTitle,
                    sessionName: sessionPendingRename?.title ?? "",
                    onCancel: {
                        showRenameSheet = false
                        sessionPendingRename = nil
                    },
                    onSave: { Task { await saveRenameAndDismiss() } }
                )
            }
            .alert(
                "main.delete_session_title",
                isPresented: deleteConfirmPresented
            ) {
                Button("common.delete", role: .destructive) {
                    guard let session = sessionPendingDelete else { return }
                    Task { await deleteSessionConfirmed(session) }
                }
                Button("common.cancel", role: .cancel) {
                    sessionPendingDelete = nil
                }
            } message: {
                if let session = sessionPendingDelete {
                    Text(
                        L10n.format(
                            "main.delete_session_message_format",
                            session.title
                        )
                    )
                }
            }
            .alert(
                "main.session_alert",
                isPresented: sessionActionErrorPresented
            ) {
                Button("common.ok", role: .cancel) {
                    sessionActionError = nil
                }
            } message: {
                Text(sessionActionError ?? "")
            }
            .searchable(text: $searchText, prompt: "main.search_prompt")
            .task {
                guard !didLoadSessionsOnce else { return }
                didLoadSessionsOnce = true
                await loadSessions(showFullScreenLoading: true)
            }
            .onChange(of: searchText) { _, newValue in
                Task { await runSearch(query: newValue) }
            }
            .onReceive(
                NotificationCenter.default
                    .publisher(for: .kbSessionThreadDidChange)
            ) { notification in
                if let previousId = notification
                    .userInfo?[KBNotificationUserInfoKey.previousSessionId]
                    as? String,
                    let newId = notification
                        .userInfo?[KBNotificationUserInfoKey.sessionId]
                        as? String {
                    remapNavigationPathAfterDraftPromote(
                        fromDraftId: previousId,
                        toSessionId: newId
                    )
                }
                Task { await loadSessions(showFullScreenLoading: false) }
            }
            .onReceive(
                NotificationCenter.default
                    .publisher(for: .kbAuthSessionDidChange)
            ) { _ in
                Task { await handleAuthSessionDidChange() }
            }
            .onChange(of: navigationPath.count) { oldCount, newCount in
                // Swipe-back from a draft chat: composer is persisted on disappear;
                // refresh local-draft rows so non-empty drafts appear in the list.
                if newCount < oldCount {
                    refreshLocalDraftRows()
                }
            }
    }

    private var mainListBase: some View {
        mainStackContent
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .navigationTitle("main.title")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showNotifications = true
                    } label: {
                        Label("notifications.title", systemImage: "bell")
                    }
                    .badge(notificationBadge.unreadCount)
                    .accessibilityIdentifier("main.notifications")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        SessionsArchiveView(client: apiClient)
                    } label: {
                        Label(
                            "sessions.archive.title",
                            systemImage: "archivebox"
                        )
                    }
                    .accessibilityIdentifier("main.archive")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            openLocalDraftChat()
                        } label: {
                            Label(
                                "main.new_session",
                                systemImage: "plus.circle"
                            )
                        }
                        .accessibilityIdentifier("main.newSession")

                        NavigationLink {
                            ChangedFilesView(filesClient: filesClient)
                        } label: {
                            Label(
                                "main.changed_files",
                                systemImage: "doc.text.magnifyingglass"
                            )
                        }
                    } label: {
                        Label("main.more", systemImage: "ellipsis.circle")
                    }
                    .accessibilityIdentifier("main.more")
                }
            }
    }

    private var sessionActionErrorPresented: Binding<Bool> {
        Binding(
            get: { sessionActionError != nil },
            set: { if !$0 { sessionActionError = nil } }
        )
    }

    private var postRecordReviewPresented: Binding<Bool> {
        Binding(
            get: { voiceViewModel.showPostRecordReview },
            set: { newValue in
                if !newValue {
                    voiceViewModel.dismissPostRecordReview()
                }
            }
        )
    }

    private var recordingErrorPresented: Binding<Bool> {
        Binding(
            get: { voiceViewModel.errorMessage != nil },
            set: { newValue in
                if !newValue {
                    voiceViewModel.clearError()
                }
            }
        )
    }

    private var postRecordReviewSheet: some View {
        PostRecordingReviewSheet(
            viewModel: voiceViewModel,
            sessions: sessions,
            voiceRouting: voiceRouting
        )
    }

    private func handleScenePhaseChange(_ newPhase: ScenePhase) {
        voiceViewModel.handleScenePhaseChange(newPhase)
        guard newPhase == .active else { return }
        voiceRouting.refreshExpiryIfNeeded()
        Task { await loadSessions(showFullScreenLoading: false) }
        Task { await notificationBadge.refresh() }
        HealthBackgroundSyncCoordinator.shared.syncOnBecomeActiveIfNeeded()
    }

    private func configureMainListOnAppear() {
        // Voice recording lives in Chat composer and Apple Watch — not on the session list.
        voiceViewModel.recordingFinishedOutsideChatHandler = nil
        updateMainScreenDebugGesture(isOnMainList: navigationPath.isEmpty)
        Task { await notificationBadge.refresh() }
    }

    private var notificationsSheet: some View {
        NavigationStack {
            NotificationsListView { sessionId in
                showNotifications = false
                selectedTab = .sessions
                Task { @MainActor in
                    await openSessionFromDeepLink(sessionId: String(sessionId))
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.close") { showNotifications = false }
                }
            }
        }
    }

    private func openDeepLinkedSessionIfNeeded(_ sessionId: String?) {
        guard let sessionId else { return }
        selectedTab = .sessions
        Task { @MainActor in
            await openSessionFromDeepLink(sessionId: sessionId)
            deepLinkSessionId = nil
        }
    }

    func updateMainScreenDebugGesture(isOnMainList: Bool) {
        // Available on the session list and on Settings (not inside an open chat).
        let enabled = selectedTab == .settings || isOnMainList
        ThreeFingerSwipeDownInstaller.shared.setEnabled(enabled) {
            debugQuickActions.presentDebugMenuFromMainGesture()
        }
    }

    var isSearchActive: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var deleteConfirmPresented: Binding<Bool> {
        Binding(
            get: { sessionPendingDelete != nil },
            set: { if !$0 { sessionPendingDelete = nil } }
        )
    }

    @ViewBuilder private var mainStackContent: some View {
        if isLoading, sessions.isEmpty {
            ProgressView("main.loading_sessions")
        } else if let loadError {
            ContentUnavailableView(
                "main.could_not_load",
                systemImage: "exclamationmark.triangle",
                description: Text(loadError)
            )
        } else if displayedSessions.isEmpty {
            ContentUnavailableView(
                isSearchActive ? "main.no_matches" : "main.no_sessions",
                systemImage: isSearchActive ? "magnifyingglass"
                    : "bubble.left.and.bubble.right",
                description: Text(
                    isSearchActive
                        ? "main.no_matches_hint"
                        : "main.no_sessions_hint"
                )
            )
        } else {
            sessionsList
        }
    }

    private var sessionsList: some View {
        List {
            if sessionsSyncStatus.showsBanner {
                SyncStatusBannerView(status: sessionsSyncStatus)
                    .listRowInsets(
                        EdgeInsets(
                            top: sessionsSyncStatus.isProminent ? 6 : 0,
                            leading: 0,
                            bottom: sessionsSyncStatus.isProminent ? 2 : 0,
                            trailing: 0
                        )
                    )
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }

            if let notice = voiceRouting.defaultExpiredNotice {
                VoiceDefaultExpiredBanner(notice: notice) {
                    withAnimation(.easeOut(duration: 0.2)) {
                        voiceRouting.dismissDefaultExpiredNotice()
                    }
                }
                .listRowInsets(
                    EdgeInsets(top: 6, leading: 0, bottom: 2, trailing: 0)
                )
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            }

            Section {
                ForEach(displayedSessions) { session in
                    sessionRow(session)
                        .listRowBackground(Palette.Background.surface.color)
                }
            }
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(8)
        .scrollContentBackground(.hidden)
        .background(Palette.Background.page.color)
        .refreshable {
            await loadSessions(showFullScreenLoading: false)
        }
    }
}
