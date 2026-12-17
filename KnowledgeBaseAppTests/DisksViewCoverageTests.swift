@testable import KnowledgeBaseApp
import XCTest

@MainActor
final class DisksViewCoverageTests: XCTestCase {
    func testYandexBrowserAndDialogsRender() async {
        let connected = seededModel(path: "/photos/pics")
        let root = seededModel(path: "/")
        root.folders = []
        await ViewCoverageHost.render(
            YandexDiskSettingsView(
                model: YandexDiskSettingsModel(),
                loadOnAppear: false
            )
        )
        await ViewCoverageHost.render(
            YandexDiskSettingsView(model: connected, loadOnAppear: false)
        )
        await ViewCoverageHost.render(
            YandexDiskSettingsView(model: root, loadOnAppear: false)
        )
        await ViewCoverageHost.render(
            YandexDiskSettingsView(
                model: connected,
                showsCreate: true,
                loadOnAppear: false
            )
        )
        await ViewCoverageHost.render(
            YandexDiskSettingsView(
                model: connected,
                confirmsUnbind: true,
                loadOnAppear: false
            )
        )
    }

    func testDiskListRowsRender() async {
        await ViewCoverageHost.render(
            DisksSettingsView(loadOnAppear: false)
        )
        await ViewCoverageHost.render(
            DisksSettingsView(yandex: .add, loadOnAppear: false)
        )
        await ViewCoverageHost.render(
            DisksSettingsView(yandex: .reauth, loadOnAppear: false)
        )
        await ViewCoverageHost.render(
            DisksSettingsView(
                yandex: .open("/photos"),
                notice: "note",
                loadOnAppear: false
            )
        )
        await ViewCoverageHost.render(AccountSettingsView())
    }

    private func seededModel(path: String) -> YandexDiskSettingsModel {
        let model = YandexDiskSettingsModel()
        model.binding = StorageBinding(
            id: 7,
            provider: "yandex_disk",
            status: "active",
            remoteRoot: "/photos",
            meta: StorageBinding.Meta(folderChosen: true)
        )
        model.path = path
        model.folders = [DiskFolder(name: "pics", path: "/photos/pics")]
        model.notice = "note"
        model.busy = true
        return model
    }
}
