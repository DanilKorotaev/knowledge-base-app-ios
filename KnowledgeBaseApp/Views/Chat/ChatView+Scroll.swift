import SwiftUI
import UIKit

extension ChatView {
    func resetChatScrollState() {
        isChatScrollReady = false
        userHasScrolled = false
        suppressPaginationUntil = .distantPast
        ChatPaginationLogger.scrollStateReset()
    }

    func armChatScrollAfterInitialLoad() {
        let armedAt = CFAbsoluteTimeGetCurrent()
        isChatScrollReady = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            isChatScrollReady = true
            let ms = Int((CFAbsoluteTimeGetCurrent() - armedAt) * 1_000)
            ChatOpenLogger.initialLayoutReady(
                sessionId: viewModel.session.id,
                milliseconds: ms
            )
            ChatPaginationLogger.scrollArmed(afterSeconds: 0.4)
            if let sample = latestScrollSample, sample.isNearOldestEdge {
                userHasScrolled = true
                requestOlderMessagesIfNeeded(source: "post-arm-edge")
            }
        }
    }

    /// With a plain `VStack`, `onAppear` on bubbles fires once at layout — not when scrolling to the top.
    /// Use scroll geometry (near oldest edge) as the primary load-older trigger.
    func considerPaginationFromScrollGeometry(
        _ sample: ScrollPaginationSample
    ) {
        guard sample.isNearOldestEdge else { return }
        guard isChatScrollReady else { return }
        userHasScrolled = true
        requestOlderMessagesIfNeeded(source: "scroll-geometry")
    }

    func schedulePostSettlePaginationCheck() {
        DispatchQueue.main
            .asyncAfter(deadline: .now() + Self.paginationSettleDelay + 0.05) {
                guard isChatScrollReady, userHasScrolled else { return }
                guard Date() >= suppressPaginationUntil else { return }
                guard latestScrollSample?.isNearOldestEdge == true else {
                    return
                }
                requestOlderMessagesIfNeeded(source: "post-settle")
            }
    }

    func topLoadSentinelDidAppear() {
        guard isChatScrollReady, userHasScrolled else { return }
        requestOlderMessagesIfNeeded(source: "top-sentinel")
    }

    func oldestMessageDidAppear(_ messageId: String) {
        let firstId = viewModel.messages.first?.id
        ChatPaginationLogger.oldestMessageAppeared(
            messageId: messageId,
            firstMessageId: firstId
        )
        guard isChatScrollReady else {
            ChatPaginationLogger
                .requestBlocked("isChatScrollReady=false", context: "onAppear")
            return
        }
        guard userHasScrolled else {
            ChatPaginationLogger
                .requestBlocked("userHasScrolled=false", context: "onAppear")
            return
        }
        guard messageId == firstId else { return }
        requestOlderMessagesIfNeeded(source: "onAppear")
    }

    func requestOlderMessagesIfNeeded(source: String) {
        if Date() < suppressPaginationUntil {
            ChatPaginationLogger.requestBlocked("pagination "
                + "settle window", context: source)
            return
        }
        if !viewModel.hasMoreOlder {
            ChatPaginationLogger
                .requestBlocked("hasMoreOlder=false", context: source)
            return
        }
        if viewModel.isLoadingOlder {
            ChatPaginationLogger
                .requestBlocked("isLoadingOlder=true", context: source)
            return
        }
        if viewModel.isLoading {
            ChatPaginationLogger
                .requestBlocked("isLoading=true", context: source)
            return
        }
        ChatPaginationLogger.requestStarted(
            source: source,
            anchorId: viewModel.messages.first?.id
        )
        Task { await viewModel.loadOlder() }
    }

    func applyScrollIntent(_ intent: ChatScrollIntent, proxy: ScrollViewProxy) {
        guard intent != .none else { return }
        switch intent {
        case .none:
            break
        case .scrollToBottom:
            proxy.scrollTo(bottomScrollID, anchor: .bottom)
        case .preserve(let messageId):
            // Restore anchor after prepend once suppress window is active (avoids cascade + jump).
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                proxy.scrollTo(messageId, anchor: .top)
            }
        }
        ChatPaginationLogger.scrollIntent(intent)
        viewModel.acknowledgeScrollIntent()
    }

    var useKnowledgeBaseBinding: Binding<Bool> {
        Binding(
            get: { viewModel.useKnowledgeBase },
            set: { enabled in
                viewModel.setUseKnowledgeBase(enabled)
                voiceRouting.useKnowledgeBase = enabled
            }
        )
    }

    func bindVoiceRoutingToCurrentSession() {
        ChatOpenLogger.viewAppeared(sessionId: viewModel.session.id)
        voiceRouting.activeSessionId = viewModel.session.id
        voiceRouting.useKnowledgeBase = viewModel.useKnowledgeBase
        voiceRouting.usesComposerDraft = true
        voiceViewModel.deferToComposer = true
        voiceViewModel.onComposerRecordingFinished = { url in
            Task { await viewModel.enqueueVoiceRecording(audioURL: url) }
        }
        ChatSessionFocusTracker.shared.setFocusedSessionId(viewModel.session.id)
    }

    @MainActor
    func saveRenameFromChat() async {
        do {
            try await viewModel.renameSession(to: renameTitle)
            showRenameSheet = false
        } catch {
            renameError = error.localizedDescription
        }
    }

    @MainActor
    func createAndPresentShareLink() async {
        isCreatingShareLink = true
        defer { isCreatingShareLink = false }
        do {
            let link = try await viewModel.createShareLink()
            shareSheetURL = link.shareURL
        } catch {
            renameError = error.localizedDescription
        }
    }

    func dismissKeyboard() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }
}
