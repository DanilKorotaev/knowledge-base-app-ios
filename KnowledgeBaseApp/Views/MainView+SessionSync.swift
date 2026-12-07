import SwiftUI

extension MainView {
    @MainActor
    func finishSessionsRefreshSuccess(
        fetched: [KBSession],
        hadLocalData: Bool,
        refreshStarted: Date
    ) async {
        let localDraftIds = Set(buildLocalDraftSessions().map(\.id))
        pinnedStore.prune(
            validSessionIds: Set(fetched.map(\.id)).union(localDraftIds)
        )
        SessionKBModeStore.shared.prune(
            validSessionIds: Set(fetched.map(\.id)).union(localDraftIds)
        )
        sessions = sessionsWithLocalDrafts(fetched)
        sessionCache.saveSessions(fetched)
        voiceRouting.refreshExpiryIfNeeded()
        if hadLocalData {
            await SyncRefreshPresentation.ensureMinimumDwell(
                since: refreshStarted
            )
        }
        withAnimation(.easeInOut(duration: 0.35)) {
            sessionsSyncStatus = .upToDate(lastSyncedAt: Date())
        }
    }

    @MainActor
    func finishSessionsRefreshFailure(
        error: Error,
        hadLocalData: Bool,
        refreshStarted: Date
    ) async {
        refreshLocalDraftRows()
        let lastSynced = sessionCache.lastSessionsSyncAt()
        let next = SyncNetworkError.failureStatus(
            error: error,
            lastSyncedAt: hadLocalData ? lastSynced : nil,
            isPathOnline: NetworkPathMonitor.shared.isOnline
        )
        if hadLocalData {
            await SyncRefreshPresentation.ensureMinimumDwell(
                since: refreshStarted
            )
            withAnimation(.easeInOut(duration: 0.35)) {
                sessionsSyncStatus = next
            }
            return
        }
        if case .offline = next {
            loadError = L10n.string("network.no_connection")
        } else {
            loadError = SyncNetworkError.userFacingFailureMessage(for: error)
        }
        sessionsSyncStatus = next
    }

    @MainActor
    func finishSessionsRefreshOffline(
        hadLocalData: Bool,
        refreshStarted: Date
    ) async {
        refreshLocalDraftRows()
        if hadLocalData {
            await SyncRefreshPresentation.ensureMinimumDwell(
                since: refreshStarted
            )
            withAnimation(.easeInOut(duration: 0.35)) {
                sessionsSyncStatus = .offline(
                    lastSyncedAt: sessionCache.lastSessionsSyncAt()
                )
            }
            return
        }
        loadError = L10n.string("network.no_connection")
        sessionsSyncStatus = .offline(lastSyncedAt: nil)
    }
}
