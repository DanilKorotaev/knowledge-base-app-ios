import AuthenticationServices
import SwiftUI

struct YandexDiskSettingsView: View {
    @State private var path = "/"
    @State private var folders: [DiskFolder] = []
    @State private var binding: StorageBinding?
    @State private var enabled = false
    @State private var notice = ""
    @State private var busy = false
    @State private var session: YandexOAuthSession?

    var body: some View {
        Form {
            if !notice.isEmpty {
                Section {
                    Text(notice)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            if enabled, binding == nil || binding?.status == "needs_reauth" {
                Section {
                    Button("settings.yandex.connect") {
                        Task { await connect() }
                    }
                    .disabled(busy)
                }
            }
            if let binding, binding.status == "active" {
                folderSection(binding)
            }
        }
        .navigationTitle("settings.yandex.title")
        .task { await reload() }
    }

    private func folderSection(_ binding: StorageBinding) -> some View {
        Section {
            Text(path)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if path != "/" {
                Button("settings.yandex.up") {
                    Task { await open(YandexDiskPath.parent(of: path)) }
                }
            }
            ForEach(folders) { folder in
                Button(folder.name) {
                    Task { await open(folder.path) }
                }
            }
            Button(chooseTitle) {
                Task { await choose(path) }
            }
            Button("settings.yandex.download") {
                Task { await sync(binding.id) }
            }
        } header: {
            Text("settings.yandex.folder")
        }
    }

    private var chooseTitle: LocalizedStringKey {
        path == "/"
            ? "settings.yandex.whole_disk"
            : "settings.yandex.this_folder"
    }

    private func client() -> URLSessionStorageAPIClient? {
        URLSessionStorageAPIClient()
    }

    private func reload() async {
        guard let client = client() else {
            notice = String(localized: "settings.yandex.no_server")
            return
        }
        do {
            try await load(client)
        } catch {
            notice = message(error)
        }
    }

    private func load(_ client: URLSessionStorageAPIClient) async throws {
        enabled = try await client.providers().yandexDisk.enabled
        let row = try await client.bindings().first { item in
            item.provider == "yandex_disk" && item.status != "disabled"
        }
        binding = row
        notice = try await notice(for: row, client: client)
    }

    private func notice(
        for row: StorageBinding?,
        client: URLSessionStorageAPIClient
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

    private func connect() async {
        guard let client = client(), let base = apiBaseURL else {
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

    private var apiBaseURL: URL? {
        AppConfiguration.url(for: AppConfiguration.Keys.apiBaseURL)
    }

    private func connectNotice(_ result: String) -> String {
        switch result {
        case "connected":
            return String(localized: "settings.yandex.pick")
        case "denied":
            return String(localized: "settings.yandex.denied")
        default:
            return String(localized: "settings.yandex.failed")
        }
    }

    private func open(_ next: String) async {
        guard let client = client() else { return }
        await open(next, client: client)
    }

    private func open(
        _ next: String,
        client: URLSessionStorageAPIClient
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
        guard let client = client(), let id = binding?.id else { return }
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
        guard let client = client() else { return }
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

    private func message(_ error: Error) -> String {
        if case let StorageAPIError.invalidResponse(_, apiMessage) = error,
           let apiMessage {
            return apiMessage
        }
        return String(localized: "settings.yandex.failed")
    }

    private func chosenNotice(_ path: String) -> String {
        if path == "/" {
            return String(localized: "settings.yandex.chosen_root")
        }
        return String(localized: "settings.yandex.chosen_prefix") + path
    }
}

@MainActor
final class YandexOAuthSession: NSObject,
    ASWebAuthenticationPresentationContextProviding {
    private var auth: ASWebAuthenticationSession?

    func start(url: URL, host: String) async -> String {
        await withCheckedContinuation { continuation in
            let gate = NSLock()
            var resumed = false
            func finish(_ value: String) {
                gate.lock()
                defer { gate.unlock() }
                guard !resumed else { return }
                resumed = true
                continuation.resume(returning: value)
            }
            let session = ASWebAuthenticationSession(
                url: url,
                callback: .https(host: host, path: "/app/")
            ) { callback, error in
                finish(self.callbackResult(callback, error: error))
            }
            session.presentationContextProvider = self
            auth = session
            if !session.start() {
                finish("error")
            }
        }
    }

    func presentationAnchor(
        for session: ASWebAuthenticationSession
    ) -> ASPresentationAnchor {
        #if canImport(UIKit)
        let scenes = UIApplication.shared.connectedScenes.compactMap {
            $0 as? UIWindowScene
        }
        let window = scenes.flatMap(\.windows).first {
            $0.isKeyWindow
        }
        if let window {
            return window
        }
        #endif
        return ASPresentationAnchor()
    }

    private func callbackResult(
        _ callback: URL?,
        error: Error?
    ) -> String {
        if let error = error as? ASWebAuthenticationSessionError,
           error.code == .canceledLogin {
            return "denied"
        }
        return YandexOAuthCallback.result(from: callback)
    }
}
