@testable import KnowledgeBaseApp
import XCTest

@MainActor
final class YandexDiskSettingsModelTests: XCTestCase {
    func testReloadWithoutClientAsksForServer() async {
        let model = YandexDiskSettingsModel()
        model.makeClient = { nil }
        await model.reload()
        XCTAssertEqual(
            model.notice,
            String(localized: "settings.yandex.no_server")
        )
    }

    func testDisabledProvider() async {
        let fake = FakeYandexSettingsClient()
        fake.enabled = false
        let model = model(fake)
        await model.reload()
        XCTAssertFalse(model.enabled)
        XCTAssertFalse(model.showConnect)
        XCTAssertEqual(
            model.notice,
            String(localized: "settings.yandex.disabled")
        )
    }

    func testMissingBindingAsksToConnect() async {
        let model = model(FakeYandexSettingsClient())
        await model.reload()
        XCTAssertTrue(model.showConnect)
        XCTAssertEqual(
            model.notice,
            String(localized: "settings.yandex.not_connected")
        )
    }

    func testNeedsReauthShowsConnect() async {
        let fake = FakeYandexSettingsClient()
        fake.bindings = [binding(status: "needs_reauth", chosen: false)]
        let model = model(fake)
        await model.reload()
        XCTAssertTrue(model.showConnect)
        XCTAssertEqual(
            model.notice,
            String(localized: "settings.yandex.reauth")
        )
    }

    func testActiveFolderListsChildren() async {
        let fake = FakeYandexSettingsClient()
        fake.bindings = [binding()]
        fake.folders = [DiskFolder(name: "pics", path: "/photos/pics")]
        let model = model(fake)
        await model.reload()
        XCTAssertTrue(model.showFolder)
        XCTAssertEqual(model.path, "/photos")
        XCTAssertEqual(model.folders.map(\.name), ["pics"])
        XCTAssertEqual(
            model.notice,
            String(localized: "settings.yandex.chosen_prefix") + "/photos"
        )
    }

    func testUnchosenFolderOpensRoot() async {
        let fake = FakeYandexSettingsClient()
        fake.bindings = [binding(root: "/", chosen: false)]
        let model = model(fake)
        await model.reload()
        XCTAssertEqual(model.path, "/")
        XCTAssertEqual(
            model.notice,
            String(localized: "settings.yandex.pick")
        )
    }

    func testWholeDiskNotice() async {
        let fake = FakeYandexSettingsClient()
        fake.bindings = [binding(root: "/", chosen: true)]
        let model = model(fake)
        await model.reload()
        XCTAssertEqual(
            model.notice,
            String(localized: "settings.yandex.chosen_root")
        )
    }

    func testOpenParentAndChooseAndSync() async {
        let fake = FakeYandexSettingsClient()
        fake.bindings = [binding(root: "/photos/pics")]
        let model = model(fake)
        await model.reload()
        await model.openParent()
        XCTAssertEqual(fake.folderPath, "/photos")
        await model.chooseCurrentFolder()
        XCTAssertEqual(fake.chosenPath, "/photos")
        await model.syncCurrent()
        let prefix = String(localized: "settings.yandex.synced_prefix")
        let removed = String(localized: "settings.yandex.deleted_prefix")
        XCTAssertEqual(model.notice, "\(prefix) 3, \(removed) 2")
    }

    func testAPIErrorUsesServerMessage() async {
        let fake = FakeYandexSettingsClient()
        fake.error = StorageAPIError.invalidResponse(
            statusCode: 400,
            apiMessage: "Nope"
        )
        let model = model(fake)
        await model.reload()
        XCTAssertEqual(model.notice, "Nope")
    }

    func testConnectNotices() {
        let model = YandexDiskSettingsModel()
        XCTAssertEqual(
            model.connectNotice("connected"),
            String(localized: "settings.yandex.pick")
        )
        XCTAssertEqual(
            model.connectNotice("denied"),
            String(localized: "settings.yandex.denied")
        )
        XCTAssertEqual(
            model.connectNotice("error"),
            String(localized: "settings.yandex.failed")
        )
    }

    private func model(
        _ fake: FakeYandexSettingsClient
    ) -> YandexDiskSettingsModel {
        let model = YandexDiskSettingsModel()
        model.makeClient = { fake }
        return model
    }

    private func binding(
        status: String = "active",
        root: String = "/photos",
        chosen: Bool = true
    ) -> StorageBinding {
        StorageBinding(
            id: 7,
            provider: "yandex_disk",
            status: status,
            remoteRoot: root,
            meta: StorageBinding.Meta(folderChosen: chosen)
        )
    }
}

final class FakeYandexSettingsClient: YandexSettingsClient {
    var enabled = true
    var bindings: [StorageBinding] = []
    var folders: [DiskFolder] = []
    var syncResult = YandexSyncResult(
        downloaded: 3,
        skipped: 1,
        deleted: 2
    )
    var error: Error?
    var folderPath: String?
    var chosenPath: String?

    func providers() async throws -> StorageProviders {
        try throwIfNeeded()
        return StorageProviders(
            yandexDisk: StorageProviders.Flag(enabled: enabled)
        )
    }

    func bindings() async throws -> [StorageBinding] {
        try throwIfNeeded()
        return bindings
    }

    func startYandexOAuth() async throws -> URL {
        try throwIfNeeded()
        guard let url = URL(string: "https://oauth.yandex.ru/authorize") else {
            throw StorageAPIError.missingBaseURL
        }
        return url
    }

    func folders(
        bindingID: Int,
        path: String
    ) async throws -> [DiskFolder] {
        try throwIfNeeded()
        folderPath = path
        XCTAssertEqual(bindingID, 7)
        return folders
    }

    func chooseFolder(
        bindingID: Int,
        path: String
    ) async throws -> StorageBinding {
        try throwIfNeeded()
        chosenPath = path
        return StorageBinding(
            id: bindingID,
            provider: "yandex_disk",
            status: "active",
            remoteRoot: path,
            meta: StorageBinding.Meta(folderChosen: true)
        )
    }

    func sync(bindingID: Int) async throws -> YandexSyncResult {
        try throwIfNeeded()
        XCTAssertEqual(bindingID, 7)
        return syncResult
    }

    private func throwIfNeeded() throws {
        if let error { throw error }
    }
}
