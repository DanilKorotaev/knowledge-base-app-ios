@testable import KnowledgeBaseApp
import SwiftUI
import Testing

@MainActor
@Suite("Sync status banner coverage")
struct SyncStatusBannerCoverageTests {
    @Test("render quiet and prominent sync banners")
    func renderBanners() async {
        await ViewCoverageHost.render(
            SyncStatusBannerView(
                status: .upToDate(lastSyncedAt: Date())
            )
        )
        await ViewCoverageHost.render(
            SyncStatusBannerView(status: .refreshing)
        )
        await ViewCoverageHost.render(
            SyncStatusBannerView(
                status: .offline(lastSyncedAt: Date().addingTimeInterval(-120))
            )
        )
        await ViewCoverageHost.render(
            SyncStatusBannerView(
                status: .offline(lastSyncedAt: nil)
            )
        )
        await ViewCoverageHost.render(
            SyncStatusBannerView(
                status: .failed(
                    message: "Timeout",
                    lastSyncedAt: Date().addingTimeInterval(-3_600)
                )
            )
        )
        await ViewCoverageHost.render(
            SyncStatusBannerView(
                status: .failed(message: "", lastSyncedAt: nil)
            )
        )
    }
}
