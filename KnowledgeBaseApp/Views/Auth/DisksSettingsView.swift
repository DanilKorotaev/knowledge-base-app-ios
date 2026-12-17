import SwiftUI

struct DisksSettingsView: View {
    @Bindable private var authSession = AuthSessionStore.shared
    @State private var yandex: DisksListLogic.YandexRow
    @State private var busy = false
    @State private var notice: String
    private let loadOnAppear: Bool

    init(
        yandex: DisksListLogic.YandexRow = .hidden,
        notice: String = "",
        loadOnAppear: Bool = true
    ) {
        _yandex = State(initialValue: yandex)
        _notice = State(initialValue: notice)
        self.loadOnAppear = loadOnAppear
    }

    var body: some View {
        List {
            Section {
                NavigationLink(value: SettingsRoute.kbFolder) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("settings.disks.nextcloud")
                        Text(folderPath)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                yandexRow
            }
            if !notice.isEmpty {
                Section {
                    Text(notice)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
            }
        }
        .navigationTitle("settings.disks.title")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if loadOnAppear { await reload() }
        }
    }

    @ViewBuilder private var yandexRow: some View {
        switch yandex {
        case .hidden:
            EmptyView()
        case .add:
            Button("settings.disks.add_yandex") {
                Task { await connect() }
            }
            .disabled(busy)
        case .reauth:
            Button("settings.yandex.reauth") {
                Task { await connect() }
            }
            .disabled(busy)
        case let .open(path):
            NavigationLink(value: SettingsRoute.yandexDisk) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("settings.yandex.title")
                    Text(path)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
    }

    private var folderPath: String {
        let path = authSession.currentUser?.kbFolder ?? "/"
        return path.isEmpty ? "/" : path
    }

    private func reload() async {
        guard let client = URLSessionStorageAPIClient() else {
            notice = AppCopy.text("settings.yandex.no_server")
            return
        }
        do {
            let enabled = try await client.providers().yandexDisk.enabled
            let binding = try await client.bindings().first { item in
                item.provider == "yandex_disk" && item.status != "disabled"
            }
            yandex = DisksListLogic.yandexRow(
                enabled: enabled,
                binding: binding
            )
            notice = ""
        } catch {
            notice = AppCopy.text("settings.yandex.failed")
        }
    }

    private func connect() async {
        guard let client = URLSessionStorageAPIClient(),
              let base = AppConfiguration.url(
                for: AppConfiguration.Keys.apiBaseURL
              ) else { return }
        busy = true
        defer { busy = false }
        do {
            let authorize = try await client.startYandexOAuth()
            let oauth = YandexOAuthSession()
            _ = await oauth.start(url: authorize, host: base.host ?? "")
            await reload()
        } catch {
            notice = AppCopy.text("settings.yandex.failed")
        }
    }
}
