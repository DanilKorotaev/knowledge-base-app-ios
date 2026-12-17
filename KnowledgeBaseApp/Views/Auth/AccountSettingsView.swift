import SwiftUI

/// Account detail (`Screen / Account`): folder, change password, sign out.
struct AccountSettingsView: View {
    @Bindable private var authSession = AuthSessionStore.shared
    @State private var showChangePassword = false

    private var displayName: String {
        authSession.currentUser?.login
            ?? String(localized: "auth.signed_in")
    }

    private var pathLabel: String {
        let vault = authSession.currentUser?.vaultRootRelative ?? ""
        let host = authSession.savedAccounts
            .first { $0.id == authSession.activeAccountId }
            .map(accountHost(_:))
            ?? ""
        if vault.isEmpty {
            return host.isEmpty ? displayName : host
        }
        if host.isEmpty {
            return vault
        }
        return "\(vault) · \(host)"
    }

    var body: some View {
        Form {
            Section {
                HStack(spacing: 14) {
                    accountMark
                    VStack(alignment: .leading, spacing: 4) {
                        Text(displayName)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Palette.Text.primary.color)
                        Text(pathLabel)
                            .font(.subheadline)
                            .foregroundStyle(Palette.Text.secondary.color)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 4)
            }

            Section {
                NavigationLink(value: SettingsRoute.disks) {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("settings.disks.title")
                                .foregroundStyle(Palette.Text.primary.color)
                            Text(folderPath)
                                .font(.caption)
                                .foregroundStyle(Palette.Text.secondary.color)
                                .lineLimit(2)
                        }
                    } icon: {
                        Image(systemName: "externaldrive")
                            .foregroundStyle(Palette.Icon.primary.color)
                    }
                }
            }

            Section {
                Button("auth.change_password") {
                    showChangePassword = true
                }
                .foregroundStyle(Palette.Text.link.color)

                Button("auth.sign_out", role: .destructive) {
                    Task { await authSession.clear(logoutRemote: true) }
                }
                .accessibilityIdentifier("auth.sign_out")
            } footer: {
                Text("auth.sign_out_footer")
            }
        }
        .navigationTitle("auth.account_title")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showChangePassword) {
            ChangePasswordView { showChangePassword = false }
        }
    }

    private var accountMark: some View {
        Text(String(displayName.prefix(1)).uppercased())
            .font(.title3.weight(.semibold))
            .foregroundStyle(Palette.Text.primary.color)
            .frame(width: 48, height: 48)
            .background(Palette.Background.elevated.color)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var folderPath: String {
        let path = authSession.currentUser?.kbFolder ?? "/"
        return path.isEmpty ? "/" : path
    }

    private func accountHost(_ account: SavedAccount) -> String {
        URL(string: account.apiBaseURL)?.host ?? account.apiBaseURL
    }
}
