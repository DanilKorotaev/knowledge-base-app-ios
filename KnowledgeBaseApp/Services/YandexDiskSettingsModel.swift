import Foundation

@MainActor
@Observable
final class YandexDiskSettingsModel {
    var path = "/"
    var folders: [DiskFolder] = []
    var binding: StorageBinding?
    var enabled = false
    var notice = ""
    var busy = false
    var makeClient: () -> (any YandexSettingsClient)? = {
        URLSessionStorageAPIClient()
    }

    var showConnect: Bool {
        enabled && (binding == nil || binding?.status == "needs_reauth")
    }

    var showFolder: Bool {
        binding?.status == "active"
    }

    private var session: YandexOAuthSession?

    func reload() async {
        guard let client = makeClient() else {
            notice = String(localized: "settings.yandex.no_server")
            return
        }
        do {
            try await load(client)
        } catch {
            notice = message(error)
        }
    }

    func openParent() async {
        await open(YandexDiskPath.parent(of: path))
    }

    func open(_ next: String) async {
        guard let client = makeClient() else { return }
        await open(next, client: client)
    }

    func chooseCurrentFolder() async {
        await choose(path)
    }

    func syncCurrent() async {
        guard let id = binding?.id else { return }
        await sync(id)
    }

    func connect() async {
        guard let client = makeClient(), let base = apiBaseURL else {
            return
        }
        busy = true
        defer { busy = false }
        do {
            let authorize = try await client.startYandexOAuth()
            let oauth = YandexOAuthSession()
            session = oauth
            let result = await oauth.start(
                url: authorize,
                host: base.host ?? ""
            )
            notice = connectNotice(result)
            await reload()
        } catch {
            notice = message(error)
        }
    }

    func connectNotice(_ result: String) -> String {
        switch result {
        case "connected":
            return String(localized: "settings.yandex.pick")
        case "denied":
            return String(localized: "settings.yandex.denied")
        default:
            return String(localized: "settings.yandex.failed")
        }
    }

    func message(_ error: Error) -> String {
        if case let StorageAPIError.invalidResponse(_, apiMessage) = error,
           let apiMessage {
            return apiMessage
        }
        return String(localized: "settings.yandex.failed")
    }

    private var apiBaseURL: URL? {
        AppConfiguration.url(for: AppConfiguration.Keys.apiBaseURL)
    }

    private func load(_ client: any YandexSettingsClient) async throws {
        enabled = try await client.providers().yandexDisk.enabled
        let row = try await client.bindings().first { item in
            item.provider == "yandex_disk" && item.status != "disabled"
        }
        binding = row
        notice = try await notice(for: row, client: client)
    }

    private func notice(
        for row: StorageBinding?,
        client: any YandexSettingsClient
    ) async throws -> String {
        guard enabled else {
            return String(localized: "settings.yandex.disabled")
        }
        guard let row else {
            return String(localized: "settings.yandex.not_connected")
        }
        if row.status == "needs_reauth" {
            return String(localized: "settings.yandex.reauth")
        }
        if row.folderChosen {
            await open(row.remoteRoot, client: client)
            return chosenNotice(row.remoteRoot)
        }
        await open("/", client: client)
        return String(localized: "settings.yandex.pick")
    }

    private func open(
        _ next: String,
        client: any YandexSettingsClient
    ) async {
        guard let id = binding?.id else { return }
        do {
            folders = try await client.folders(bindingID: id, path: next)
            path = next
        } catch {
            notice = message(error)
        }
    }

    private func choose(_ next: String) async {
        guard let client = makeClient(), let id = binding?.id else { return }
        busy = true
        defer { busy = false }
        do {
            binding = try await client.chooseFolder(
                bindingID: id,
                path: next
            )
            notice = chosenNotice(next)
        } catch {
            notice = message(error)
        }
    }

    private func sync(_ id: Int) async {
        guard let client = makeClient() else { return }
        busy = true
        defer { busy = false }
        do {
            let result = try await client.sync(bindingID: id)
            notice = syncNotice(result)
        } catch {
            notice = message(error)
        }
    }

    private func syncNotice(_ result: YandexSyncResult) -> String {
        let downloaded = result.downloaded
        let deleted = result.deleted ?? 0
        let prefix = String(localized: "settings.yandex.synced_prefix")
        let removed = String(localized: "settings.yandex.deleted_prefix")
        return "\(prefix) \(downloaded), \(removed) \(deleted)"
    }

    private func chosenNotice(_ path: String) -> String {
        if path == "/" {
            return String(localized: "settings.yandex.chosen_root")
        }
        return String(localized: "settings.yandex.chosen_prefix") + path
    }
}
