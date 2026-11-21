import SwiftUI

struct MainView: View {
    enum RootTab: Hashable {
        case sessions
        case boards
        case actions
        case health
        case settings
    }

    let apiClient: KnowledgeBaseAPIClientProtocol
    private let chatClient: ChatAPIClientProtocol
    private let filesClient: FilesAPIClientProtocol
    private let attachmentLoader: KBAttachmentLoaderProtocol?
    @Binding var deepLinkVoiceRecording: Bool
    @Binding var deepLinkSessionId: String?
    @State var selectedTab: RootTab = .sessions
    @State var sessions: [KBSession] = []
    @State var searchResults: [KBSession]?
    @State var searchText = ""
    @State var isSearching = false
    @State var loadError: String?
    @State var isLoading = false
    @State var sessionsSyncStatus: SyncStatus = .idle
    @State private var didLoadSessionsOnce = false
    @State private var voiceViewModel: VoiceRecordingViewModel
    @State var voiceRouting = VoiceRoutingContext()
    @State var sessionPendingDelete: KBSession?
    @State var sessionPendingRename: KBSession?
    @State var renameTitle = ""
    @State var showRenameSheet = false
    @State var sessionPendingVoiceDefault: KBSession?
    @State var selectedVoiceDefaultTTL: DefaultVoiceSessionTTL = .oneHour
    @State var sessionActionError: String?
    @State var navigationPath = NavigationPath()
    @State private var settingsPath = NavigationPath()
    @State var pinnedStore = PinnedSessionsStore.shared
    @State private var debugQuickActions = DebugQuickActionsController.shared
    @State private var appActions = KBAppActionCenter.shared
    @State private var notificationBadge = NotificationBadgeStore.shared
    @State private var showNotifications = false
    @AppStorage("kb.health.sync_enabled") private var healthSyncEnabled = false
    @AppStorage("kb.boards.enabled") private var boardsOverviewEnabled = true
    let sessionCache: SessionCacheStoreProtocol
    @Environment(\.scenePhase) private var scenePhase

    init(
        apiClient: KnowledgeBaseAPIClientProtocol = MainView.makeSessionClient(),
        chatClient: ChatAPIClientProtocol = MainView.makeChatClient(),
        filesClient: FilesAPIClientProtocol = MainView.makeFilesClient(),
        attachmentLoader: KBAttachmentLoaderProtocol? = nil,
        sessionCache: SessionCacheStoreProtocol = FileOfflineCacheStore.shared,
        deepLinkVoiceRecording: Binding<Bool> = .constant(false),
        deepLinkSessionId: Binding<String?> = .constant(nil)
    ) {
        self.apiClient = apiClient
        self.chatClient = chatClient
        self.filesClient = filesClient
        self.sessionCache = sessionCache
        self.attachmentLoader = attachmentLoader ?? MainView.makeAttachmentLoader()
        self._deepLinkVoiceRecording = deepLinkVoiceRecording
        self._deepLinkSessionId = deepLinkSessionId
        _voiceViewModel = State(initialValue: VoiceRecordingViewModel(chatClient: chatClient))
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack(path: $navigationPath) {
                mainListWithDebugChrome
                    // Hide tab bar from the stack root as soon as path is non-empty so the
                    // bar animates away with the push (destination-only hide is too late).
                    .toolbar(navigationPath.isEmpty ? .automatic : .hidden, for: .tabBar)
                    .navigationDestination(for: KBSession.self) { session in
                        ChatView(
                            session: session,
                            chatClient: chatClient,
                            sessionCreator: apiClient,
                            attachmentLoader: attachmentLoader
                        )
                        // Safety net if root toolbar hasn't applied yet.
                        .toolbar(.hidden, for: .tabBar)
                    }
            }
            .tabItem {
                Label("tab.chats", systemImage: "bubble.left.and.bubble.right")
            }
            .accessibilityIdentifier("tab.chats")
            .tag(RootTab.sessions)

            if boardsOverviewEnabled {
                BoardsTabView()
                    .tabItem {
                        Label("tab.overview", systemImage: "square.grid.2x2")
                    }
                    .accessibilityIdentifier("tab.overview")
                    .tag(RootTab.boards)
            }

            ActionsTabView()
                .tabItem {
                    Label("tab.actions", systemImage: "bolt.horizontal.circle")
                }
                .accessibilityIdentifier("tab.actions")
                .tag(RootTab.actions)

            if healthSyncEnabled {
                NavigationStack {
                    HealthTabView()
                }
                .tabItem {
                    Label("tab.health", systemImage: "heart.text.square")
                }
                .accessibilityIdentifier("tab.health")
                .tag(RootTab.health)
            }

            NavigationStack(path: $settingsPath) {
                SettingsView()
                    .toolbar(settingsPath.isEmpty ? .automatic : .hidden, for: .tabBar)
                    .navigationDestination(for: SettingsRoute.self) { route in
                        switch route {
                        case .offlineCache:
                            OfflineCacheManagementView()
                                .toolbar(.hidden, for: .tabBar)
                        case .health:
                            HealthSettingsView()
                                .toolbar(.hidden, for: .tabBar)
                        case .boards:
                            BoardsSettingsView()
                                .toolbar(.hidden, for: .tabBar)
                        case .kbFolder:
                            KnowledgeBaseFolderSettingsView()
                                .toolbar(.hidden, for: .tabBar)
                        case .ingress:
                            IngressSettingsView()
                                .toolbar(.hidden, for: .tabBar)
                        }
                    }
            }
            .tabItem {
                Label("tab.settings", systemImage: "gearshape")
            }
            .accessibilityIdentifier("tab.settings")
            .tag(RootTab.settings)
        }
        .environment(voiceRouting)
        .onChange(of: healthSyncEnabled) { _, enabled in
            if !enabled, selectedTab == .health {
                selectedTab = .sessions
            }
        }
        .onChange(of: boardsOverviewEnabled) { _, enabled in
            if !enabled, selectedTab == .boards {
                selectedTab = .sessions
            }
        }
        .environment(voiceViewModel)
        .onAppear {
            updateMainScreenDebugGesture(isOnMainList: selectedTab == .sessions && navigationPath.isEmpty)
        }
        .onChange(of: appActions.pendingTab) { _, tab in
            guard let tab else { return }
            switch tab {
            case .sessions: selectedTab = .sessions
            case .boards:
                if boardsOverviewEnabled { selectedTab = .boards }
            case .actions: selectedTab = .actions
            case .health:
                if healthSyncEnabled { selectedTab = .health }
            case .settings: selectedTab = .settings
            }
            appActions.pendingTab = nil
        }
        .onChange(of: appActions.pendingSessionId, initial: true) { _, sessionId in
            guard let sessionId else { return }
            selectedTab = .sessions
            Task { @MainActor in
                await openSessionFromDeepLink(sessionId: sessionId)
                appActions.clearPendingSession()
            }
        }
        .onChange(of: appActions.pendingOpenDebugMenu) { _, open in
            guard open else { return }
            appActions.pendingOpenDebugMenu = false
            debugQuickActions.presentDebugMenuFromMainGesture()
        }
        .onChange(of: appActions.pendingShareLogs) { _, share in
            guard share else { return }
            appActions.pendingShareLogs = false
            debugQuickActions.showSendLogsConfirm = true
        }
        .onChange(of: appActions.pendingComposeCamera) { _, request in
            guard let request else { return }
            selectedTab = .sessions
            Task { @MainActor in
                if let sessionId = request.sessionId {
                    await openSessionFromDeepLink(sessionId: sessionId)
                } else {
                    navigationPath = NavigationPath()
                    openLocalDraftChat()
                }
                // `pendingComposeCamera` stays until ChatComposer opens the camera.
            }
        }
        .alert(
            appActions.pendingAlert?.title ?? "",
            isPresented: Binding(
                get: { appActions.pendingAlert != nil },
                set: { if !$0 { appActions.clearPendingAlert() } }
            )
        ) {
            Button("common.ok", role: .cancel) {
                appActions.clearPendingAlert()
            }
        } message: {
            Text(appActions.pendingAlert?.message ?? "")
        }
        .sheet(
            item: Binding(
                get: { appActions.pendingRemoteUI },
                set: { if $0 == nil { appActions.clearPendingRemoteUI() } }
            )
        ) { request in
            RemoteUIHostView(initialURL: request.url, title: request.title)
        }
    }

    /// Split modifiers across helpers so the Swift type checker stays fast.
    private var mainListWithDebugChrome: some View {
        mainListWithVoiceChrome
            .onChange(of: navigationPath.count) { _, count in
                updateMainScreenDebugGesture(isOnMainList: count == 0)
            }
            .onChange(of: selectedTab) { _, tab in
                updateMainScreenDebugGesture(isOnMainList: tab == .sessions && navigationPath.isEmpty)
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
                        voiceRouting.setDefaultVoiceSession(session, ttl: selectedVoiceDefaultTTL)
                        sessionPendingVoiceDefault = nil
                    }
                )
            }
            .sheet(isPresented: postRecordReviewPresented) {
                postRecordReviewSheet
            }
            .alert("main.recording_alert", isPresented: recordingErrorPresented) {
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
            .alert("main.delete_session_title", isPresented: deleteConfirmPresented) {
                Button("common.delete", role: .destructive) {
                    guard let session = sessionPendingDelete else { return }
                    Task { await deleteSessionConfirmed(session) }
                }
                Button("common.cancel", role: .cancel) {
                    sessionPendingDelete = nil
                }
            } message: {
                if let session = sessionPendingDelete {
                    Text(L10n.format("main.delete_session_message_format", session.title))
                }
            }
            .alert("main.session_alert", isPresented: sessionActionErrorPresented) {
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
            .onReceive(NotificationCenter.default.publisher(for: .kbSessionThreadDidChange)) { _ in
                Task { await loadSessions(showFullScreenLoading: false) }
            }
            .onReceive(NotificationCenter.default.publisher(for: .kbAuthSessionDidChange)) { _ in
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
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        Task { await loadSessions(showFullScreenLoading: false) }
                    } label: {
                        Label("common.refresh", systemImage: "arrow.clockwise")
                    }
                    .disabled(isLoading)
                }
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
                        Label("sessions.archive.title", systemImage: "archivebox")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        openLocalDraftChat()
                    } label: {
                        Label("main.new_session", systemImage: "plus.circle.fill")
                    }
                    .accessibilityIdentifier("main.newSession")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        ChangedFilesView(filesClient: filesClient)
                    } label: {
                        Label("main.changed_files", systemImage: "doc.text.magnifyingglass")
                    }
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

    private func updateMainScreenDebugGesture(isOnMainList: Bool) {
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

    @ViewBuilder
    private var mainStackContent: some View {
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
                systemImage: isSearchActive ? "magnifyingglass" : "bubble.left.and.bubble.right",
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
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }

            if let notice = voiceRouting.defaultExpiredNotice {
                VoiceDefaultExpiredBanner(notice: notice) {
                    withAnimation(.easeOut(duration: 0.2)) {
                        voiceRouting.dismissDefaultExpiredNotice()
                    }
                }
                .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 4, trailing: 0))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            }

            ForEach(displayedSessions) { session in
                sessionRow(session)
            }
        }
        .refreshable {
            await loadSessions(showFullScreenLoading: false)
        }
    }

    /// Shared with `StubChatAPIClient` so demo session messages stay in sync without a server.
    private static let stubStore = InMemoryKBStore()

    private static func remoteBundle() -> URLSessionKnowledgeBaseAPIClient? {
        guard !UITestRuntime.isUITesting else { return nil }
        return URLSessionKnowledgeBaseAPIClient()
    }

    private static func makeSessionClient() -> KnowledgeBaseAPIClientProtocol {
        if let remote = remoteBundle() {
            return remote
        }
        return StubKnowledgeBaseAPIClient(store: stubStore)
    }

    private static func makeChatClient() -> ChatAPIClientProtocol {
        if let remote = remoteBundle() {
            return remote
        }
        return StubChatAPIClient(store: stubStore)
    }

    private static func makeFilesClient() -> FilesAPIClientProtocol {
        if let remote = remoteBundle() {
            return remote
        }
        return StubFilesAPIClient()
    }

    private static func makeAttachmentLoader() -> KBAttachmentLoaderProtocol? {
        let inner: KBAttachmentLoaderProtocol = remoteBundle() ?? StubAttachmentLoader()
        return CachingAttachmentLoader(inner: inner, cache: FileAttachmentDiskCache.shared)
    }
}

#Preview {
    MainView(
        apiClient: StubKnowledgeBaseAPIClient(store: InMemoryKBStore()),
        chatClient: StubChatAPIClient(store: InMemoryKBStore()),
        filesClient: StubFilesAPIClient(),
        deepLinkVoiceRecording: .constant(false),
        deepLinkSessionId: .constant(nil)
    )
}
