import Foundation

/// Navigation destination for a chat screen.
///
/// `navigationID` is fixed for the lifetime of the push so draft → server promote
/// can update `seedSession` without SwiftUI treating the path entry as a new route
/// (which would destroy `ChatView` mid-send).
struct ChatRoute: Hashable {
    /// Stable identity for `NavigationStack` / `Hashable` — never changes on promote.
    let navigationID: UUID
    /// Session used to construct `ChatView` / `ChatViewModel` at push time (may be remapped).
    let seedSession: KBSession

    static func push(_ session: KBSession) -> ChatRoute {
        ChatRoute(navigationID: UUID(), seedSession: session)
    }

    func replacingSeed(_ session: KBSession) -> ChatRoute {
        ChatRoute(navigationID: navigationID, seedSession: session)
    }

    static func == (lhs: ChatRoute, rhs: ChatRoute) -> Bool {
        lhs.navigationID == rhs.navigationID
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(navigationID)
    }
}

enum ChatNavigationPath {
    /// Keeps the open chat on screen after `draft:` → server promote.
    @discardableResult
    static func remapPromotedDraft(
        path: inout [ChatRoute],
        fromDraftId: String,
        toSessionId: String
    ) -> Bool {
        guard let index = path.lastIndex(where: {
            $0.seedSession.id == fromDraftId
        }) else {
            return false
        }
        let previous = path[index].seedSession
        let promoted = KBSession(
            id: toSessionId,
            title: previous.title,
            messageCount: previous.messageCount,
            updatedAt: previous.updatedAt ?? Date(),
            useKnowledgeBase: previous.useKnowledgeBase
        )
        path[index] = path[index].replacingSeed(promoted)
        return true
    }
}
