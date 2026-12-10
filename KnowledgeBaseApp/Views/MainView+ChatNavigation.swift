import SwiftUI

extension MainView {
    /// Push an empty draft chat; server session is created on first send.
    func openLocalDraftChat() {
        openSession(KBSession.makeLocalDraft(useKnowledgeBase: true))
    }

    func openSession(_ session: KBSession) {
        ChatOpenLogger.sessionRowTapped(sessionId: session.id)
        navigationPath.append(ChatRoute.push(session))
    }

    /// After draft promote: keep the same `navigationID` so ChatView stays.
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

    /// Widget / Watch deep link: open voice-default (or newest) chat.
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
}
