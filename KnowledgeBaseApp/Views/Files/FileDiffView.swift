import SwiftUI
import WebKit

struct FileDiffView: View {
    let file: KBChangedFile
    let filesClient: FilesAPIClientProtocol
    var onReverted: () -> Void

    @Environment(\.dismiss)
    private var dismiss
    @State private var confirmRevert = false
    @State private var isReverting = false
    @State private var errorMessage: String?
    @State private var isOpening = false
    @State private var openLink: KBFileOpenLink?
    @State private var previewURL: URL?
    @State private var diffMode: DiffMode = .unified

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(file.path)
                    .font(.title3.weight(.semibold))
                Text(file.changeKind)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Picker("diff.mode", selection: $diffMode) {
                    ForEach(DiffMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                switch diffMode {
                case .unified:
                    UnifiedFileDiffView(
                        beforeText: file.beforeText,
                        afterText: file.afterText
                    )
                case .split:
                    SplitFileDiffView(
                        beforeText: file.beforeText,
                        afterText: file.afterText
                    )
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
        }
        .navigationTitle("diff.title")
        .navigationBarTitleDisplayMode(.inline)
        .hidesTabBarWhenPushed()
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        Task { await open(mode: .nextcloudApp) }
                    } label: {
                        Label("diff.open_nextcloud", systemImage: "cloud")
                    }
                    Button {
                        Task { await open(mode: .safari) }
                    } label: {
                        Label("diff.open_safari", systemImage: "safari")
                    }
                    Button {
                        Task { await openHere() }
                    } label: {
                        Label("diff.open_here", systemImage: "eye")
                    }
                } label: {
                    if isOpening {
                        ProgressView()
                    } else {
                        Label("diff.open", systemImage: "ellipsis.circle")
                    }
                }
                .disabled(isOpening)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("diff.revert", role: .destructive) {
                    confirmRevert = true
                }
                .disabled(isReverting)
            }
        }
        .confirmationDialog(
            "diff.revert_confirm",
            isPresented: $confirmRevert,
            titleVisibility: .visible
        ) {
            Button("diff.revert", role: .destructive) {
                Task { await revert() }
            }
            Button("common.cancel", role: .cancel) {}
        }
        .alert("diff.revert", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("common.ok", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
        .sheet(item: Binding(
            get: { previewURL.map(IdentifiableURL.init) },
            set: { newValue in
                previewURL = newValue?.url
            }
        )) { item in
            NavigationStack {
                FilePreviewWebView(url: item.url)
                    .ignoresSafeArea(edges: .bottom)
                    .navigationTitle("diff.current_version")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("common.done") {
                                previewURL = nil
                            }
                        }
                    }
            }
        }
    }

    @MainActor
    private func resolveOpenLink() async throws -> KBFileOpenLink {
        if let openLink {
            return openLink
        }
        let link = try await filesClient.createOpenLink(fileId: file.id)
        openLink = link
        return link
    }

    @MainActor
    private func open(mode: NextcloudFileOpenMode) async {
        isOpening = true
        defer { isOpening = false }
        do {
            let link = try await resolveOpenLink()
            NextcloudFileOpener.open(link, mode: mode)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func openHere() async {
        isOpening = true
        defer { isOpening = false }
        do {
            let link = try await resolveOpenLink()
            previewURL = link.webURL
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func revert() async {
        isReverting = true
        defer { isReverting = false }
        do {
            try await filesClient.revertFile(id: file.id)
            onReverted()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
