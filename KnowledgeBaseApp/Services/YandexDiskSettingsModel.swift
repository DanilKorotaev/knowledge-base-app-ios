import Foundation

enum DisksListLogic {
    enum YandexRow: Equatable {
        case hidden
        case add
        case open(String)
        case reauth
    }

    static func yandexRow(
        enabled: Bool,
        binding: StorageBinding?
    ) -> YandexRow {
        guard let binding, binding.status != "disabled" else {
            return enabled ? .add : .hidden
        }
        if binding.status == "needs_reauth" {
            return .reauth
        }
        let path = binding.folderChosen ? binding.remoteRoot : "/"
        return .open(path)
    }
}

@MainActor
@Observable
final class YandexDiskSettingsModel {
    var path = "/"
    var folders: [DiskFolder] = []
    var binding: StorageBinding?
    var notice = ""
    var busy = false
    var didUnbind = false
    var makeClient: () -> (any YandexSettingsClient)? = {
        URLSessionStorageAPIClient()
    }

    var needsConnect: Bool {
        binding == nil || binding?.status == "needs_reauth"
    }

    var chosenPath: String? {
        guard binding?.folderChosen == true else { return nil }
        return binding?.remoteRoot
    }

    func reload() async {
        guard let client = makeClient() else {
            notice = AppCopy.text("settings.yandex.no_server")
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

    func chooseCurrent() async {
        guard let client = makeClient(), let id = binding?.id else { return }
        busy = true
        defer { busy = false }
        do {
            binding = try await client.chooseFolder(
                bindingID: id,
                path: path
            )
            notice = ""
        } catch {
            notice = message(error)
        }
    }

    func create(name: String) async {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let client = makeClient(),
              let id = binding?.id else { return }
        busy = true
        defer { busy = false }
        do {
            let created = try await client.createFolder(
                bindingID: id,
                name: trimmed,
                parent: path
            )
            binding = created.binding
            folders = created.folders
            path = created.path
            notice = ""
        } catch {
            notice = message(error)
        }
    }

    func unbind(deleteLocal: Bool) async {
        guard let client = makeClient(), let id = binding?.id else { return }
        busy = true
        defer { busy = false }
        do {
            try await client.deleteBinding(
                bindingID: id,
                deleteLocal: deleteLocal
            )
            didUnbind = true
        } catch {
            notice = message(error)
        }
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
            return AppCopy.text("settings.yandex.pick")
        case "denied":
            return AppCopy.text("settings.yandex.denied")
        default:
            return AppCopy.text("settings.yandex.failed")
        }
    }

    private var apiBaseURL: URL? {
        AppConfiguration.url(for: AppConfiguration.Keys.apiBaseURL)
    }

    private func load(_ client: any YandexSettingsClient) async throws {
        let row = try await client.bindings().first { item in
            item.provider == "yandex_disk" && item.status != "disabled"
        }
        binding = row
        guard let row, row.status != "needs_reauth" else {
            notice = row == nil
                ? AppCopy.text("settings.yandex.not_connected")
                : AppCopy.text("settings.yandex.reauth")
            return
        }
        let start = row.folderChosen ? row.remoteRoot : "/"
        notice = ""
        await open(start, client: client)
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

    private func message(_ error: Error) -> String {
        if case let StorageAPIError.invalidResponse(code, apiMessage) = error {
            if code == 409 {
                return AppCopy.text("settings.yandex.exists")
            }
            if let apiMessage {
                return apiMessage
            }
        }
        return AppCopy.text("settings.yandex.failed")
    }
}
