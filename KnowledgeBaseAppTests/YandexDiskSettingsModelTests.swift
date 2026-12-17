@testable import KnowledgeBaseApp
import XCTest

final class DisksListLogicTests: XCTestCase {
    func testHiddenWhenProviderIsOffAndNothingIsBound() {
        XCTAssertEqual(
            DisksListLogic.yandexRow(enabled: false, binding: nil),
            .hidden
        )
    }

    func testAddWhenProviderIsOn() {
        XCTAssertEqual(
            DisksListLogic.yandexRow(enabled: true, binding: nil),
            .add
        )
    }

    func testOpenShowsChosenFolder() {
        let row = sampleBinding(root: "/photos", chosen: true)
        XCTAssertEqual(
            DisksListLogic.yandexRow(enabled: false, binding: row),
            .open("/photos")
        )
    }

    func testReauthStaysVisible() {
        let row = sampleBinding(status: "needs_reauth", chosen: false)
        XCTAssertEqual(
            DisksListLogic.yandexRow(enabled: true, binding: row),
            .reauth
        )
    }
}

@MainActor
final class YandexDiskSettingsModelTests: XCTestCase {
    func testReloadWithoutClientAsksForServer() async {
        let model = YandexDiskSettingsModel()
        model.makeClient = { nil }
        await model.reload()
        XCTAssertEqual(
            model.notice,
            AppCopy.text("settings.yandex.no_server")
        )
    }

    func testActiveFolderListsChildren() async {
        let fake = FakeYandexSettingsClient()
        fake.bindings = [sampleBinding()]
        fake.folders = [DiskFolder(name: "pics", path: "/photos/pics")]
        let model = model(fake)
        await model.reload()
        XCTAssertFalse(model.needsConnect)
        XCTAssertEqual(model.path, "/photos")
        XCTAssertEqual(model.folders.map(\.name), ["pics"])
    }

    func testChooseAndCreateAndUnbind() async {
        let fake = FakeYandexSettingsClient()
        fake.bindings = [sampleBinding(root: "/photos/pics")]
        let model = model(fake)
        await model.reload()
        await model.openParent()
        XCTAssertEqual(fake.folderPath, "/photos")
        await model.chooseCurrent()
        XCTAssertEqual(fake.chosenPath, "/photos")
        await model.create(name: "Notes")
        XCTAssertEqual(fake.createdName, "Notes")
        XCTAssertEqual(fake.createdParent, "/photos")
        await model.unbind(deleteLocal: true)
        XCTAssertEqual(fake.deletedLocal, true)
        XCTAssertTrue(model.didUnbind)
    }

    func testExistingFolderUsesAppLanguage() async {
        let fake = FakeYandexSettingsClient()
        fake.bindings = [sampleBinding()]
        fake.error = StorageAPIError.invalidResponse(
            statusCode: 409,
            apiMessage: "Такая папка уже есть"
        )
        let model = model(fake)
        await model.reload()
        fake.error = StorageAPIError.invalidResponse(
            statusCode: 409,
            apiMessage: "Такая папка уже есть"
        )
        await model.create(name: "Notes")
        XCTAssertEqual(
            model.notice,
            AppCopy.text("settings.yandex.exists")
        )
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
            AppCopy.text("settings.yandex.pick")
        )
        XCTAssertEqual(
            model.connectNotice("denied"),
            AppCopy.text("settings.yandex.denied")
        )
        XCTAssertEqual(
            model.connectNotice("error"),
            AppCopy.text("settings.yandex.failed")
        )
    }

    private func model(
        _ fake: FakeYandexSettingsClient
    ) -> YandexDiskSettingsModel {
        let model = YandexDiskSettingsModel()
        model.makeClient = { fake }
        return model
    }
}

private func sampleBinding(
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

final class FakeYandexSettingsClient: YandexSettingsClient {
    var bindings: [StorageBinding] = []
    var folders: [DiskFolder] = []
    var error: Error?
    var folderPath: String?
    var chosenPath: String?
    var createdName: String?
    var createdParent: String?
    var deletedLocal: Bool?

    func providers() async throws -> StorageProviders {
        try throwIfNeeded()
        return StorageProviders(
            nextcloud: StorageProviders.Flag(enabled: true),
            yandexDisk: StorageProviders.Flag(enabled: true)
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

    func createFolder(
        bindingID: Int,
        name: String,
        parent: String
    ) async throws -> YandexFolderCreateResult {
        try throwIfNeeded()
        createdName = name
        createdParent = parent
        let created = parent == "/" ? "/\(name)" : "\(parent)/\(name)"
        return YandexFolderCreateResult(
            path: parent,
            created: created,
            folders: folders,
            binding: StorageBinding(
                id: bindingID,
                provider: "yandex_disk",
                status: "active",
                remoteRoot: created,
                meta: StorageBinding.Meta(folderChosen: true)
            )
        )
    }

    func deleteBinding(
        bindingID: Int,
        deleteLocal: Bool
    ) async throws {
        try throwIfNeeded()
        XCTAssertEqual(bindingID, 7)
        deletedLocal = deleteLocal
    }

    func sync(bindingID: Int) async throws -> YandexSyncResult {
        try throwIfNeeded()
        return YandexSyncResult(downloaded: 0, skipped: nil, deleted: nil)
    }

    private func throwIfNeeded() throws {
        if let error { throw error }
    }
}
