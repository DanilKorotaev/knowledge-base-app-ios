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
    let filesClient: FilesAPIClientProtocol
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
    @State var didLoadSessionsOnce = false
    @State var voiceViewModel: VoiceRecordingViewModel
    @State var voiceRouting = VoiceRoutingContext()
    @State var sessionPendingDelete: KBSession?
    @State var sessionPendingRename: KBSession?
    @State var renameTitle = ""
    @State var showRenameSheet = false
    @State var sessionPendingVoiceDefault: KBSession?
    @State var selectedVoiceDefaultTTL: DefaultVoiceSessionTTL = .oneHour
    @State var sessionActionError: String?
    /// Typed path so draft→server promote can remap seed without popping the chat.
    @State var navigationPath: [ChatRoute] = []
    @State private var settingsPath = NavigationPath()
    @State var pinnedStore = PinnedSessionsStore.shared
    @State var debugQuickActions = DebugQuickActionsController.shared
    @State private var appActions = KBAppActionCenter.shared
    @State var notificationBadge = NotificationBadgeStore.shared
    @State var showNotifications = false
    @AppStorage("kb.health.sync_enabled")
    private var healthSyncEnabled = false
    @AppStorage("kb.boards.enabled")
    private var boardsOverviewEnabled = true
    let sessionCache: SessionCacheStoreProtocol
    @Environment(\.scenePhase)
    var scenePhase

    init(
        apiClient: KnowledgeBaseAPIClientProtocol
            = MainView.makeSessionClient(),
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
        self.attachmentLoader = attachmentLoader
            ?? MainView.makeAttachmentLoader()
        self._deepLinkVoiceRecording = deepLinkVoiceRecording
        self._deepLinkSessionId = deepLinkSessionId
        _voiceViewModel = State(
            initialValue: VoiceRecordingViewModel(chatClient: chatClient)
        )
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack(path: $navigationPath) {
                mainListWithDebugChrome
                    // Hide tab bar from the stack root as soon as path is non-empty so the
                    // bar animates away with the push (destination-only hide is too late).
                    .toolbar(
                        navigationPath.isEmpty ? .automatic : .hidden,
                        for: .tabBar
                    )
                    .navigationDestination(for: ChatRoute.self) { route in
                        ChatView(
                            session: route.seedSession,
                            chatClient: chatClient,
                            sessionCreator: apiClient,
                            attachmentLoader: attachmentLoader
                        )
                        // Safety net if root toolbar hasn't applied yet.
                        .toolbar(.hidden, for: .tabBar)
                        // Keep one ChatView identity for this navigation push.
                        .id(route.navigationID)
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
                    .toolbar(
                        settingsPath.isEmpty ? .automatic : .hidden,
                        for: .tabBar
                    )
                    .navigationDestination(for: SettingsRoute.self) { route in
                        switch route {
                        case .account:
                            AccountSettingsView()
                                .toolbar(.hidden, for: .tabBar)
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
                        case .yandexDisk:
                            YandexDiskSettingsView()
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
            updateMainScreenDebugGesture(
                isOnMainList: selectedTab == .sessions && navigationPath.isEmpty
            )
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
        .onChange(
            of: appActions.pendingSessionId,
            initial: true
        ) { _, sessionId in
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
                    navigationPath = []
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
}

extension MainView {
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
        let inner: KBAttachmentLoaderProtocol
            = remoteBundle() ?? StubAttachmentLoader()
        return CachingAttachmentLoader(
            inner: inner,
            cache: FileAttachmentDiskCache.shared
        )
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
