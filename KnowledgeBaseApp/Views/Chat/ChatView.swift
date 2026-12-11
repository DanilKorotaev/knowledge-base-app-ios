import SwiftUI
import UIKit

struct ChatView: View {
    @Environment(\.scenePhase)
    var scenePhase
    @Environment(VoiceRoutingContext.self)
    var voiceRouting
    @Environment(VoiceRecordingViewModel.self)
    var voiceViewModel
    @State var viewModel: ChatViewModel
    @State var isChatScrollReady = false
    @State var userHasScrolled = false
    @State var suppressPaginationUntil: Date = .distantPast
    @State var latestScrollSample: ScrollPaginationSample?
    @State var bottomScrollID = "kb-chat-bottom"
    @State var showRenameSheet = false
    @State var renameTitle = ""
    @State var renameError: String?
    @State var isCreatingShareLink = false
    @State var shareSheetURL: URL?
    @State var showChangedFiles = false
    private let attachmentLoader: KBAttachmentLoaderProtocol?
    private let filesClient: FilesAPIClientProtocol
    /// Frozen at push time so draft→server promote does not re-run `.task` / reset scroll.
    private let chatLoadIdentity: String

    /// Pause auto-load after prepend while layout settles (prevents cascade from geometry/onAppear).
    static let paginationSettleDelay: TimeInterval = 0.85

    init(
        session: KBSession,
        chatClient: ChatAPIClientProtocol,
        sessionCreator: KnowledgeBaseAPIClientProtocol? = nil,
        attachmentLoader: KBAttachmentLoaderProtocol? = nil
    ) {
        _viewModel = State(
            initialValue: ChatViewModel(
                session: session,
                client: chatClient,
                sessionCreator: sessionCreator
            )
        )
        self.chatLoadIdentity = session.id
        self.attachmentLoader = attachmentLoader
        self.filesClient = (sessionCreator as? FilesAPIClientProtocol)
            ?? URLSessionKnowledgeBaseAPIClient()
            ?? StubFilesAPIClient()
    }

    var body: some View {
        chatRoot
    }
}

extension ChatView {
    @ViewBuilder private var chatRoot: some View {
        VStack(spacing: 0) {
            if viewModel.syncStatus.showsBanner {
                SyncStatusBannerView(status: viewModel.syncStatus)
                    .padding(.horizontal, 16)
                    .padding(
                        .top,
                        viewModel.syncStatus.isProminent ? 12 : 8
                    )
                    .padding(
                        .bottom,
                        viewModel.syncStatus.isProminent ? 8 : 4
                    )
            }

            ZStack {
                messagesScrollView

                if showsCenteredLoader {
                    ProgressView("chat.loading_messages")
                        .allowsHitTesting(false)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Tap-to-record: locked bar replaces +/mic/send; text + attachments stay.
            ChatComposerView(
                viewModel: viewModel,
                voiceViewModel: voiceViewModel
            )
            .background(Palette.Background.page.color)
        }
        .hidesTabBarWhenPushed()
        .navigationTitle(
            viewModel.session.title.isEmpty
                ? Text("session.new_title")
                : Text(viewModel.session.title)
        )
        .navigationBarTitleDisplayMode(.inline)
        .background(Palette.Background.page.color)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        renameTitle = viewModel.session.title
                        showRenameSheet = true
                    } label: {
                        Label("common.rename", systemImage: "pencil")
                    }

                    Toggle(isOn: useKnowledgeBaseBinding) {
                        Label("session.use_kb", systemImage: "books.vertical")
                    }

                    Button {
                        Task { await createAndPresentShareLink() }
                    } label: {
                        Label("chat.share", systemImage: "square.and.arrow.up")
                    }
                    .disabled(
                        viewModel.session.isLocalDraft || isCreatingShareLink
                    )

                    Button {
                        showChangedFiles = true
                    } label: {
                        Label(
                            "files.changed_title",
                            systemImage: "doc.text.magnifyingglass"
                        )
                    }
                    .disabled(viewModel.session.isLocalDraft)

                    Divider()

                    Button {
                        viewModel.toggleStructuredUIPreference()
                    } label: {
                        Label(
                            viewModel.structuredUIPreferenceEnabled
                                ? "structured_ui.toolbar_on"
                                : "structured_ui.toolbar_off",
                            systemImage: "rectangle.3.group"
                        )
                    }

                    if viewModel.structuredUIPreferenceEnabled {
                        Button("structured_ui.toolbar_start") {
                            Task { await viewModel.startStructuredUIFlow() }
                        }
                        .disabled(viewModel.isSendingUIEvent)
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel(Text("chat.overflow_menu"))
                .disabled(viewModel.isSendingUIEvent)
                .opacity(viewModel.isSendingUIEvent ? 0.55 : 1)
            }
        }
        .sheet(isPresented: $showRenameSheet) {
            RenameSessionSheet(
                title: $renameTitle,
                sessionName: viewModel.session.title.isEmpty
                    ? L10n.string("session.new_title")
                    : viewModel.session.title,
                onCancel: { showRenameSheet = false },
                onSave: {
                    Task { await saveRenameFromChat() }
                }
            )
        }
        .alert("chat.alert_title", isPresented: Binding(
            get: { renameError != nil },
            set: { if !$0 { renameError = nil } }
        )) {
            Button("common.ok", role: .cancel) { renameError = nil }
        } message: {
            Text(renameError ?? "")
        }
        .navigationDestination(isPresented: $showChangedFiles) {
            ChangedFilesView(
                filesClient: filesClient,
                sessionId: viewModel.session.isLocalDraft
                    ? nil : viewModel.session.id
            )
        }
        .sheet(isPresented: Binding(
            get: { shareSheetURL != nil },
            set: { if !$0 { shareSheetURL = nil } }
        )) {
            if let shareSheetURL {
                ShareSheet(items: [shareSheetURL])
            }
        }
        .task(id: chatLoadIdentity) {
            ChatPaginationLogger
                .sessionTaskStarted(sessionId: viewModel.session.id)
            resetChatScrollState()
            await viewModel.load()
            guard !viewModel.messages.isEmpty else { return }
            armChatScrollAfterInitialLoad()
        }
        .onReceive(
            NotificationCenter.default.publisher(for: .kbSessionThreadDidChange)
        ) { notification in
            guard let sid = notification
                .userInfo?[KBNotificationUserInfoKey.sessionId] as? String,
                  sid == viewModel.session.id,
                  !viewModel.isSending else { return }
            Task {
                await viewModel.waitForStreamRevealAnimation()
                await viewModel.reloadLatestWindow()
            }
        }
        .onReceive(
            NotificationCenter.default
                .publisher(for: AssistantReplyPhaseNotification.name)
        ) { notification in
            guard let parsed = AssistantReplyPhaseNotification
                .parse(notification),
                  parsed.sessionId == viewModel.session.id else { return }
            viewModel.applyExternalAssistantPhase(
                parsed.phase,
                activityLabel: parsed.activityLabel
            )
        }
        .onAppear {
            bindVoiceRoutingToCurrentSession()
            DebugQuickActionsController.shared
                .registerChatLogAttachHandler { url in
                    viewModel.attachDebugLogFile(from: url)
                }
            if let pending = voiceRouting.pendingComposerVoice,
               pending.sessionId == viewModel.session.id {
                voiceRouting.pendingComposerVoice = nil
                Task {
                    await viewModel
                        .enqueueVoiceRecording(audioURL: pending.audioURL)
                }
            }
        }
        .onChange(of: viewModel.session.id) { _, _ in
            bindVoiceRoutingToCurrentSession()
        }
        .onDisappear {
            voiceRouting.activeSessionId = nil
            voiceRouting.usesComposerDraft = false
            voiceViewModel.deferToComposer = false
            voiceViewModel.onComposerRecordingFinished = nil
            DebugQuickActionsController.shared.registerChatLogAttachHandler(nil)
        }
        .onChange(of: viewModel.composerDraft.text) { _, _ in
            viewModel.scheduleComposerDraftSave()
        }
        .onChange(of: scenePhase) { _, newPhase in
            voiceViewModel.handleScenePhaseChange(newPhase)
            if newPhase == .background || newPhase == .inactive {
                viewModel.persistComposerDraftNow()
                viewModel.persistInFlightReplySnapshot()
            }
            guard newPhase == .active else { return }
            Task {
                await viewModel.resumeAwaitingReplyIfNeeded()
                await viewModel.refresh()
            }
        }
        .onAppear {
            ChatSessionFocusTracker.shared
                .setFocusedSessionId(viewModel.session.id)
            Task { await viewModel.resumeAwaitingReplyIfNeeded() }
        }
        .onDisappear {
            viewModel.persistComposerDraftNow()
            if ChatSessionFocusTracker.shared.focusedSessionId == viewModel
                .session.id {
                ChatSessionFocusTracker.shared.setFocusedSessionId(nil)
            }
        }
        .alert("chat.alert_title", isPresented: Binding(
            get: {
                viewModel.errorMessage != nil
                    && viewModel.pendingSendRetry == nil
            },
            set: { if !$0 { viewModel.clearError() } }
        )) {
            Button("common.ok", role: .cancel) {
                viewModel.clearError()
            }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }
}

extension ChatView {
    @ViewBuilder private var messagesScrollView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    if viewModel.hasMoreOlder {
                        Color.clear
                            .frame(height: 1)
                            .onAppear { topLoadSentinelDidAppear() }
                    }

                    if viewModel.isLoadingOlder {
                        HStack {
                            Spacer()
                            ProgressView()
                                .padding(.vertical, 8)
                            Spacer()
                        }
                    }

                    ForEach(viewModel.messages) { message in
                        VStack(
                            alignment: message.role == .user
                                ? .trailing : .leading,
                            spacing: 6
                        ) {
                            RichMessageBubbleView(
                                message: message,
                                attachmentLoader: attachmentLoader,
                                isStructuredUISending:
                                    viewModel.isSendingUIEvent
                                    && message.id == viewModel
                                        .activeStructuredUIMessageId,
                                showsStructuredUI: true,
                                isStructuredUIInteractive: viewModel
                                    .structuredUIPreferenceEnabled
                                    && message.id == viewModel
                                        .activeStructuredUIMessageId
                            ) { actionId, componentId, values in
                                Task {
                                    await viewModel.sendStructuredUIEvent(
                                        actionId: actionId,
                                        componentId: componentId,
                                        values: values
                                    )
                                }
                            }
                            if viewModel.deliveryState(for: message.id)
                                == .sending {
                                HStack(spacing: 6) {
                                    ProgressView()
                                        .controlSize(.mini)
                                    Text(L10n.string("chat.sending"))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .frame(
                                    maxWidth: .infinity,
                                    alignment: .trailing
                                )
                                .padding(.trailing, 4)
                                .accessibilityIdentifier("chat.message.sending")
                            }
                            if viewModel.shouldShowSendRetry(for: message) {
                                MessageSendRetryBar(
                                    errorText: viewModel.pendingSendRetry?
                                        .errorDescription,
                                    isBusy: viewModel.isSending
                                ) {
                                    Task { await viewModel.retryFailedSend() }
                                }
                            }
                        }
                        .id(message.id)
                        .onAppear {
                            oldestMessageDidAppear(message.id)
                        }
                    }
                    if viewModel.isSendingUIEvent {
                        AssistantPendingBubbleView(
                            activityLabel: L10n.string("structured_ui.updating")
                        )
                        .id("__kb_structured_ui_pending__")
                    }
                    if viewModel.assistantReplyPhase.showsPlaceholder {
                        assistantReplyPhaseView
                    }
                    Color.clear
                        .frame(height: 1)
                        .id(bottomScrollID)
                }
                .padding(.horizontal)
                .padding(.top, 8)
                .padding(.bottom, 16)
            }
            .scrollBounceBehavior(.basedOnSize, axes: .vertical)
            .defaultScrollAnchor(.bottom)
            // Prefer scroll-dismiss over a list-wide tap gesture — the latter
            // fights Structured UI TextField focus and feels like huge lag.
            .scrollDismissesKeyboard(.interactively)
            .onScrollGeometryChange(
                for: ScrollPaginationSample.self
            ) { geometry in
                ScrollPaginationSample(geometry: geometry)
            } action: { _, current in
                latestScrollSample = current
                ChatPaginationLogger.scrollSample(current)
                considerPaginationFromScrollGeometry(current)
            }
            .onScrollPhaseChange { _, newPhase, _ in
                if newPhase == .interacting || newPhase ==
                    .decelerating || newPhase == .tracking {
                    userHasScrolled = true
                }
            }
            .onChange(
                of: viewModel.isLoadingOlder
            ) { wasLoadingOlder, isLoadingOlder in
                guard wasLoadingOlder, !isLoadingOlder else { return }
                suppressPaginationUntil = Date()
                    .addingTimeInterval(Self.paginationSettleDelay)
                ChatPaginationLogger.paginationSuppressed(
                    untilSeconds: Self.paginationSettleDelay
                )
                schedulePostSettlePaginationCheck()
            }
            .onChange(of: viewModel.scrollIntent) { _, intent in
                applyScrollIntent(intent, proxy: proxy)
            }
            .refreshable {
                await viewModel.refresh()
            }
        }
    }

    private var showsCenteredLoader: Bool {
        viewModel.isLoading && viewModel.messages.isEmpty
    }

    @ViewBuilder private var assistantReplyPhaseView: some View {
        switch viewModel.assistantReplyPhase {
        case .idle:
            EmptyView()
        case .waiting:
            AssistantPendingBubbleView(
                activityLabel: viewModel.cursorActivityLabel
            )
                .id("__kb_assistant_waiting__")
        case .streaming(let text) where text.isEmpty:
            AssistantPendingBubbleView(
                activityLabel: viewModel.cursorActivityLabel
            )
                .id("__kb_assistant_streaming_empty__")
        case .streaming(let text), .finalizing(let text):
            StreamingAssistantBubbleView(
                text: text,
                showsTypingIndicator: viewModel.assistantReplyPhase
                    .showsTypingIndicator,
                isFinishing: {
                    if case .finalizing = viewModel
                        .assistantReplyPhase { return true }
                    return false
                }(),
                onRevealedGrowth: { viewModel.scrollIntent = .scrollToBottom },
                onRevealComplete: { viewModel.completeStreamRevealAnimation() }
            )
            .id("__kb_assistant_streaming__")
        }
    }
}

struct MessageBubbleView: View {
    let message: KBMessage

    var body: some View {
        RichMessageBubbleView(message: message)
    }
}

#Preview {
    NavigationStack {
        ChatView(
            session: KBSession(
                id: "demo-session",
                title: "Demo",
                messageCount: 0,
                updatedAt: nil
            ),
            chatClient: StubChatAPIClient(store: InMemoryKBStore()),
            attachmentLoader: StubAttachmentLoader()
        )
    }
    .environment(VoiceRoutingContext())
    .environment(
        VoiceRecordingViewModel(
            chatClient: StubChatAPIClient(store: InMemoryKBStore())
        )
    )
}
