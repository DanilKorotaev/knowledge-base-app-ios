import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

extension SettingsView {
    var accountSection: some View {
        Section {
            NavigationLink(value: SettingsRoute.account) {
                HStack(spacing: 12) {
                    Text(String(currentLogin.prefix(1)).uppercased())
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Palette.Text.primary.color)
                        .frame(width: 44, height: 44)
                        .background(Palette.Background.elevated.color)
                        .clipShape(
                            RoundedRectangle(
                                cornerRadius: 10,
                                style: .continuous
                            )
                        )
                    VStack(alignment: .leading, spacing: 2) {
                        Text(currentLogin)
                            .foregroundStyle(Palette.Text.primary.color)
                        Text(currentAccountSubtitle)
                            .font(.caption)
                            .foregroundStyle(Palette.Text.secondary.color)
                            .lineLimit(1)
                    }
                }
            }

            if !otherAccounts.isEmpty {
                Button {
                    showSwitchPicker = true
                } label: {
                    Label(
                        "auth.switch_account",
                        systemImage: "person.2"
                    )
                }
                .foregroundStyle(Palette.Text.link.color)
            }

            Button {
                Task { await authSession.beginAddAccount() }
            } label: {
                Label("auth.add_account", systemImage: "plus")
            }
            .foregroundStyle(Palette.Text.link.color)
            .accessibilityIdentifier("auth.add_account")
        } header: {
            Text("auth.account_section")
        }
    }

    var currentAccountSubtitle: String {
        let active = authSession.savedAccounts
            .first { $0.id == authSession.activeAccountId }
        let vault = authSession.currentUser?.vaultRootRelative
            ?? active?.vaultRootRelative
            ?? ""
        let host = active.map(accountHostLabel) ?? ""
        if vault.isEmpty { return host }
        if host.isEmpty { return vault }
        return "\(vault) · \(host)"
    }

    var voiceSection: some View {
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
                    .foregroundStyle(Palette.Text.secondary.color)
            }
        } header: {
            Text("settings.voice_routing")
        } footer: {
            Text("settings.voice_footer")
        }
    }

    var featuresSection: some View {
        Section {
            NavigationLink(value: SettingsRoute.boards) {
                Label("boards.settings.title", systemImage: "square.grid.2x2")
            }
            NavigationLink(value: SettingsRoute.health) {
                Label("health.settings.title", systemImage: "heart")
            }
            NavigationLink(value: SettingsRoute.ingress) {
                Label(
                    "ingress.settings.title",
                    systemImage: "antenna.radiowaves.left.and.right"
                )
            }
            NavigationLink(value: SettingsRoute.yandexDisk) {
                Label("settings.yandex.title", systemImage: "externaldrive")
            }
        } header: {
            Text("settings.features_section")
        }
    }

    var offlineSection: some View {
        Section {
            NavigationLink(value: SettingsRoute.offlineCache) {
                Label(
                    "settings.manage_offline_cache",
                    systemImage: "externaldrive"
                )
            }
        } header: {
            Text("settings.offline")
        } footer: {
            Text("settings.offline_footer")
        }
    }

    var languageSection: some View {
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
    }

    var aboutSection: some View {
        Section {
            Button {
                copyVersionToPasteboard()
            } label: {
                HStack {
                    Text("settings.about.version")
                    Spacer()
                    Text(clientMeta.versionBuildLabel)
                        .foregroundStyle(Palette.Text.secondary.color)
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
    }

    var developerSection: some View {
        Section {
            Button {
                debugQuickActions.presentDebugMenuFromSettings()
            } label: {
                HStack {
                    Text("settings.debug_menu")
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Palette.Text.hint.color)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } header: {
            Text("settings.developer")
        } footer: {
            Text("settings.developer_hint")
        }
    }

    func accountHostLabel(_ account: SavedAccount) -> String {
        URL(string: account.apiBaseURL)?.host ?? account.apiBaseURL
    }

    func copyVersionToPasteboard() {
        #if canImport(UIKit)
        UIPasteboard.general.string = clientMeta.versionBuildLabel
        #endif
        didCopyVersion = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            didCopyVersion = false
        }
    }

    func reloadVoiceDefaultSummary() {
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

    var languagePreferenceBinding: Binding<AppLanguagePreference> {
        Binding(
            get: { languageStore.override },
            set: { languageStore.setOverride($0) }
        )
    }
}
