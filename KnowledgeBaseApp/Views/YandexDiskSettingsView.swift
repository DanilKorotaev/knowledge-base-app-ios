import AuthenticationServices
import SwiftUI

struct YandexDiskSettingsView: View {
    @State private var model = YandexDiskSettingsModel()

    var body: some View {
        Form {
            if !model.notice.isEmpty {
                Section {
                    Text(model.notice)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            if model.showConnect {
                Section {
                    Button("settings.yandex.connect") {
                        Task { await model.connect() }
                    }
                    .disabled(model.busy)
                }
            }
            if model.showFolder {
                folderSection
            }
        }
        .navigationTitle("settings.yandex.title")
        .task { await model.reload() }
    }

    private var folderSection: some View {
        Section {
            Text(model.path)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if model.path != "/" {
                Button("settings.yandex.up") {
                    Task { await model.openParent() }
                }
            }
            ForEach(model.folders) { folder in
                Button(folder.name) {
                    Task { await model.open(folder.path) }
                }
            }
            Button(chooseTitle) {
                Task { await model.chooseCurrentFolder() }
            }
            Button("settings.yandex.download") {
                Task { await model.syncCurrent() }
            }
        } header: {
            Text("settings.yandex.folder")
        }
    }

    private var chooseTitle: LocalizedStringKey {
        model.path == "/"
            ? "settings.yandex.whole_disk"
            : "settings.yandex.this_folder"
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
