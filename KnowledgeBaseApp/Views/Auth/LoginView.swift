import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Redesigned onboarding: server address first → credentials (Figma Login).
struct LoginView: View {
    enum Step: Equatable {
        case server
        case credentials
    }

    enum Field: Hashable {
        case serverURL
        case login
        case password
        case email
    }

    enum Mode: String, CaseIterable {
        case signIn
        case register
    }

    @Bindable var session = AuthSessionStore.shared
    @State var step: Step = .server
    @State var serverURL: String = ""
    @State var recentURLs: [String] = []
    @State var login = ""
    @State var password = ""
    @State var email = ""
    @State var mode: Mode = .signIn
    @State var openSignup = false
    @State var telegramAppLogin = false
    @State var telegramSession = TelegramLoginSession()
    @State var isBusy = false
    @State var errorMessage: String?
    @State var showChangePassword = false
    @State var confirmedBaseURL: URL?
    @State var isPasswordVisible = false
    @State var didCopyPassword = false
    @FocusState var focusedField: Field?

    var body: some View {
        NavigationStack {
            ScrollView {
                Group {
                    switch step {
                    case .server:
                        serverStep
                    case .credentials:
                        credentialsStep
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 12)
                .padding(.bottom, 32)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Palette.Background.page.color.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .formKeyboardBehavior { dismissKeyboard() }
            .sheet(isPresented: $showChangePassword) {
                ChangePasswordView {
                    showChangePassword = false
                }
            }
            .onAppear(perform: prepareOnAppear)
        }
    }

    private func prepareOnAppear() {
        refreshRecentURLs()
        if serverURL.isEmpty,
           let prefill = ServerURLHistoryStore.preferredPrefill() {
            serverURL = prefill
        }
        applyUITestLaunchOverrides()
    }
}

#Preview {
    LoginView()
}
