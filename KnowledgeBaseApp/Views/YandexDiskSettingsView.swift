import AuthenticationServices
import SwiftUI

struct YandexDiskSettingsView: View {
    @Environment(\.dismiss)
    private var dismiss
    @State private var model: YandexDiskSettingsModel
    @State private var showCreate: Bool
    @State private var newFolderName = ""
    @State private var confirmUnbind: Bool
    private let loadOnAppear: Bool

    @MainActor
    init(
        model: YandexDiskSettingsModel,
        showsCreate: Bool = false,
        confirmsUnbind: Bool = false,
        loadOnAppear: Bool = true
    ) {
        _model = State(initialValue: model)
        _showCreate = State(initialValue: showsCreate)
        _confirmUnbind = State(initialValue: confirmsUnbind)
        self.loadOnAppear = loadOnAppear
    }

    @MainActor
    init() {
        self.init(model: YandexDiskSettingsModel())
    }

    var body: some View {
        List {
            if model.needsConnect {
                connectSection
            } else {
                browser
            }
            if !model.notice.isEmpty {
                Section {
                    Text(model.notice)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
            }
            if model.binding != nil {
                Section {
                    Button("settings.yandex.unbind", role: .destructive) {
                        confirmUnbind = true
                    }
                    .disabled(model.busy)
                }
            }
        }
        .navigationTitle("settings.yandex.title")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if loadOnAppear { await model.reload() }
        }
        .onChange(of: model.didUnbind) { _, unbound in
            if unbound { dismiss() }
        }
        .confirmationDialog(
            "settings.yandex.unbind_title",
            isPresented: $confirmUnbind,
            titleVisibility: .visible
        ) {
            Button("settings.yandex.unbind_keep") {
                Task { await model.unbind(deleteLocal: false) }
            }
            Button("settings.yandex.unbind_delete", role: .destructive) {
                Task { await model.unbind(deleteLocal: true) }
            }
            Button("common.cancel", role: .cancel) {}
        } message: {
            Text("settings.yandex.unbind_message")
        }
        .sheet(isPresented: $showCreate) {
            createSheet
        }
        .overlay {
            if model.busy {
                ProgressView()
            }
        }
    }

    private var connectSection: some View {
        Section {
            Button("settings.yandex.connect") {
                Task { await model.connect() }
            }
            .disabled(model.busy)
        }
    }

    private var browser: some View {
        Group {
            Section {
                Text(pathTitle)
                if model.path != "/" {
                    Button("settings.yandex.up") {
                        Task { await model.openParent() }
                    }
                }
            }
            Section {
                if model.folders.isEmpty {
                    Text("settings.yandex.empty")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(model.folders) { folder in
                        Button {
                            Task { await model.open(folder.path) }
                        } label: {
                            HStack {
                                Text(folder.name)
                                Spacer()
                                if folder.path == model.chosenPath {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                }
            }
            Section {
                Button(useTitle) {
                    Task { await model.chooseCurrent() }
                }
                .disabled(model.busy || model.path == model.chosenPath)
                Button("settings.yandex.create") {
                    newFolderName = ""
                    showCreate = true
                }
                .disabled(model.busy)
            }
        }
    }

    private var pathTitle: String {
        model.path == "/"
            ? AppCopy.text("settings.yandex.use_root")
            : model.path
    }

    private var useTitle: LocalizedStringKey {
        model.path == "/"
            ? "settings.yandex.use_root"
            : "settings.yandex.use_this"
    }

    private var createSheet: some View {
        NavigationStack {
            Form {
                TextField(
                    "settings.yandex.name_placeholder",
                    text: $newFolderName
                )
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            }
            .navigationTitle("settings.yandex.create")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.cancel") { showCreate = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("common.create") {
                        let name = newFolderName
                        showCreate = false
                        Task { await model.create(name: name) }
                    }
                    .disabled(trimmedName.isEmpty || model.busy)
                }
            }
        }
        .presentationDetents([.medium])
    }

    private var trimmedName: String {
        newFolderName.trimmingCharacters(in: .whitespacesAndNewlines)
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
