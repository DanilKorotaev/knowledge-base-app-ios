import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

enum SettingsRoute: Hashable {
    case offlineCache
    case health
    case boards
    case kbFolder
    case ingress
}

struct SettingsView: View {
    @State private var voiceDefaultTitle: String?
    @State private var voiceDefaultExpiry: String?
    @State private var didCopyVersion = false
    @State private var showChangePassword = false
    @Bindable private var languageStore = AppLanguageStore.shared
    @Bindable private var authSession = AuthSessionStore.shared
    @State private var debugQuickActions = DebugQuickActionsController.shared

    private var clientMeta: KBClientMetadata { KBClientMetadata.current }

    var body: some View {
        Form {
            Section {
                if let login = authSession.currentUser?
                    .login ?? loginFromTokenFallback {
                    LabeledContent("auth.login", value: login)
                }
                if let vault = authSession.currentUser?.vaultRootRelative {
                    LabeledContent("auth.vault", value: vault)
                }
                NavigationLink(value: SettingsRoute.kbFolder) {
                    HStack {
                        Text("settings.kb_folder.title")
                        Spacer()
                        Text(authSession.currentUser?.kbFolder ?? "/")
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Button("auth.change_password") {
                    showChangePassword = true
                }

                if authSession.savedAccounts.count > 1 {
                    ForEach(authSession.savedAccounts) { account in
                        Button {
                            Task {
                                await authSession
                                    .switchToAccount(id: account.id)
                            }
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(account.login)
                                    Text(accountHostLabel(account))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if account.id == authSession.activeAccountId {
                                    Text("auth.active_badge")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .disabled(account.id == authSession.activeAccountId)
                    }
                }

                Button("auth.add_account") {
                    Task { await authSession.beginAddAccount() }
                }
                .accessibilityIdentifier("auth.add_account")

                Button("auth.sign_out", role: .destructive) {
                    Task { await authSession.clear(logoutRemote: true) }
                }
                .accessibilityIdentifier("auth.sign_out")
            } header: {
                Text("auth.account_section")
            } footer: {
                Text("auth.sign_out_footer")
            }

            Section {
                if let voiceDefaultTitle {
                    LabeledContent("common.session", value: voiceDefaultTitle)
                    if let voiceDefaultExpiry {
                        LabeledContent(
                            "settings.voice_expires",
                            value: voiceDefaultExpiry
                        )
                    } else {
                        LabeledContent(
                            "settings.voice_expires",
                            value: L10n.string("settings.voice_no_limit")
                        )
                    }
                    Button("settings.clear_voice_default", role: .destructive) {
                        DefaultVoiceSessionStore.shared.clear()
                        WatchVoiceSessionContextSync.shared.publish(nil)
                        reloadVoiceDefaultSummary()
                    }
                } else {
                    Text("settings.voice_not_set")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("settings.voice_routing")
            } footer: {
                Text("settings.voice_footer")
            }

            Section {
                NavigationLink(value: SettingsRoute.boards) {
                    Text("boards.settings.title")
                }
                NavigationLink(value: SettingsRoute.health) {
                    Text("health.settings.title")
                }
                NavigationLink(value: SettingsRoute.ingress) {
                    Text("ingress.settings.title")
                }
            } header: {
                Text("settings.features_section")
            }

            Section {
                NavigationLink(value: SettingsRoute.offlineCache) {
                    Text("settings.manage_offline_cache")
                }
            } header: {
                Text("settings.offline")
            } footer: {
                Text("settings.offline_footer")
            }

            Section {
                Picker(
                    "settings.language",
                    selection: languagePreferenceBinding
                ) {
                    Text("settings.language.system")
                        .tag(AppLanguagePreference.system)
                    Text("settings.language.english")
                        .tag(AppLanguagePreference.english)
                    Text("settings.language.russian")
                        .tag(AppLanguagePreference.russian)
                }
            } header: {
                Text("settings.language")
            }

            Section {
                Button {
                    copyVersionToPasteboard()
                } label: {
                    HStack {
                        Text("settings.about.version")
                        Spacer()
                        Text(clientMeta.versionBuildLabel)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }
                .accessibilityLabel(Text("settings.about.version"))
                .accessibilityValue(Text(clientMeta.versionBuildLabel))
            } header: {
                Text("settings.about")
            } footer: {
                Text(
                    didCopyVersion ? "settings.about.copied"
                        : "settings.about.copy_hint"
                )
            }

            Section("settings.developer") {
                Button {
                    debugQuickActions.presentDebugMenuFromSettings()
                } label: {
                    HStack {
                        Text("settings.debug_menu")
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Text("settings.developer_hint")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("settings.title")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            reloadVoiceDefaultSummary()
        }
        .sheet(isPresented: $showChangePassword) {
            ChangePasswordView { showChangePassword = false }
        }
        .task {
            await authSession.refreshProfile()
        }
    }

    private var loginFromTokenFallback: String? {
        authSession.isAuthenticated ? String(localized: "auth.signed_in") : nil
    }

    private func accountHostLabel(_ account: SavedAccount) -> String {
        URL(string: account.apiBaseURL)?.host ?? account.apiBaseURL
    }

    private func copyVersionToPasteboard() {
        #if canImport(UIKit)
        UIPasteboard.general.string = clientMeta.versionBuildLabel
        #endif
        didCopyVersion = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            didCopyVersion = false
        }
    }

    private func reloadVoiceDefaultSummary() {
        guard let preference = DefaultVoiceSessionStore.shared.load(),
            preference.isValid() else {
            voiceDefaultTitle = nil
            voiceDefaultExpiry = nil
            return
        }
        voiceDefaultTitle = preference.sessionTitle
        if let expiresAt = preference.expiresAt {
            voiceDefaultExpiry = expiresAt
                .formatted(date: .omitted, time: .shortened)
        } else {
            voiceDefaultExpiry = nil
        }
    }

    private var languagePreferenceBinding: Binding<AppLanguagePreference> {
        Binding(
            get: { languageStore.override },
            set: { languageStore.setOverride($0) }
        )
    }
}

#Preview {
    NavigationStack {
        SettingsView()
    }
}
