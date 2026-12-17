import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

enum SettingsRoute: Hashable {
    case account
    case offlineCache
    case health
    case boards
    case kbFolder
    case ingress
    case disks
    case yandexDisk
}

struct SettingsView: View {
    @State var voiceDefaultTitle: String?
    @State var voiceDefaultExpiry: String?
    @State var didCopyVersion = false
    @State var showSwitchPicker = false
    @State var pendingSwitchAccount: SavedAccount?
    @Bindable var languageStore = AppLanguageStore.shared
    @Bindable var authSession = AuthSessionStore.shared
    @State var debugQuickActions = DebugQuickActionsController.shared

    var clientMeta: KBClientMetadata { KBClientMetadata.current }

    var otherAccounts: [SavedAccount] {
        authSession.savedAccounts
            .filter { $0.id != authSession.activeAccountId }
    }

    var currentLogin: String {
        authSession.currentUser?.login
            ?? authSession.savedAccounts
            .first { $0.id == authSession.activeAccountId }?
            .login
            ?? String(localized: "auth.signed_in")
    }

    var body: some View {
        Form {
            accountSection
            voiceSection
            featuresSection
            offlineSection
            languageSection
            aboutSection
            developerSection
        }
        .navigationTitle("settings.title")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            reloadVoiceDefaultSummary()
        }
        .task {
            await authSession.refreshProfile()
        }
        .sheet(isPresented: $showSwitchPicker) {
            SwitchAccountPickerSheet(
                accounts: otherAccounts,
                onSelect: { account in
                    showSwitchPicker = false
                    pendingSwitchAccount = account
                },
                onCancel: { showSwitchPicker = false }
            )
        }
        .sheet(item: $pendingSwitchAccount) { account in
            SwitchAccountConfirmSheet(
                currentLogin: currentLogin,
                target: account,
                onConfirm: {
                    let id = account.id
                    pendingSwitchAccount = nil
                    Task { await authSession.switchToAccount(id: id) }
                },
                onCancel: { pendingSwitchAccount = nil }
            )
        }
    }
}

#Preview {
    NavigationStack {
        SettingsView()
    }
}
