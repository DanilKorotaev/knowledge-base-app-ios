import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

extension LoginView {
    var canSubmitCredentials: Bool {
        let loginOK = login.trimmingCharacters(
            in: .whitespacesAndNewlines
        ).count >= 1
        let passOK = password.count >= (mode == .register ? 8 : 1)
        return confirmedBaseURL != nil && loginOK && passOK
    }

    @MainActor
    func continueFromServer() async {
        errorMessage = nil
        guard let base = ServerProbe.normalizeBaseURL(serverURL) else {
            errorMessage = String(localized: "auth.error_bad_url")
            return
        }
        isBusy = true
        defer { isBusy = false }
        do {
            let result = try await ServerProbe.probe(baseURL: base)
            AppConfiguration.setUserString(
                base.absoluteString,
                for: AppConfiguration.Keys.apiBaseURL
            )
            ServerURLHistoryStore.remember(url: base)
            refreshRecentURLs()
            confirmedBaseURL = base
            openSignup = result.openSignup
            telegramAppLogin = result.telegramAppLogin
            if !result.openSignup {
                mode = .signIn
            }
            step = .credentials
            focusedField = .login
        } catch let error as ServerProbeError {
            errorMessage = error.localizedDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    func signInWithTelegram() async {
        errorMessage = nil
        guard
            let base = confirmedBaseURL,
            let url = TelegramAppLogin.startURL(apiBase: base)
        else {
            errorMessage = String(localized: "auth.error_bad_url")
            return
        }
        isBusy = true
        defer { isBusy = false }
        let outcome = await telegramSession.start(
            url: url,
            scheme: TelegramAppLogin.callbackScheme
        )
        switch outcome {
        case .cancelled:
            return
        case let .message(text):
            errorMessage = text
        case let .handoff(token):
            await exchangeTelegramHandoff(token, base: base)
        }
    }

    @MainActor
    private func exchangeTelegramHandoff(
        _ token: String,
        base: URL
    ) async {
        let client = URLSessionAuthAPIClient(baseURL: base)
        do {
            let tokens = try await client.exchangeTelegramHandoff(token)
            ServerURLHistoryStore.remember(url: base)
            session.apply(tokens: tokens)
            if tokens.user.mustChangePassword {
                showChangePassword = true
            }
        } catch let error as AuthAPIError {
            if case let .invalidResponse(statusCode, _) = error,
               statusCode == 403 {
                errorMessage = String(
                    localized: "auth.telegram_link_required"
                )
            } else {
                errorMessage = String(localized: "auth.telegram_failed")
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    func submitCredentials() async {
        errorMessage = nil
        guard let base = confirmedBaseURL else {
            errorMessage = String(localized: "auth.error_bad_url")
            return
        }
        let client = URLSessionAuthAPIClient(baseURL: base)
        let trimmedLogin = login.trimmingCharacters(
            in: .whitespacesAndNewlines
        )
        isBusy = true
        defer { isBusy = false }
        do {
            let tokens: AuthTokenResponse
            if mode == .register {
                tokens = try await client.register(
                    login: trimmedLogin,
                    password: password,
                    email: email.trimmingCharacters(
                        in: .whitespacesAndNewlines
                    ).nilIfEmpty
                )
            } else {
                tokens = try await client.login(
                    login: trimmedLogin,
                    password: password
                )
            }
            ServerURLHistoryStore.remember(url: base)
            session.apply(tokens: tokens)
            if tokens.user.mustChangePassword {
                showChangePassword = true
            }
        } catch let error as AuthAPIError {
            errorMessage = error.localizedDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func refreshRecentURLs() {
        recentURLs = ServerURLHistoryStore.suggestions()
    }

    func displayHost(for urlString: String) -> String {
        URL(string: urlString)?.host ?? urlString
    }

    func dismissKeyboard() {
        focusedField = nil
        #if canImport(UIKit)
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
        #endif
    }

    func copyPassword() {
        #if canImport(UIKit)
        UIPasteboard.general.string = password
        #endif
        didCopyPassword = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            didCopyPassword = false
        }
    }

    func applyUITestLaunchOverrides() {
        guard UITestRuntime.isUITesting else { return }
        let args = ProcessInfo.processInfo.arguments
        if args.contains(UITestRuntime.loginRegisterArgument) {
            seedCredentialsStep(mode: .register, telegram: false)
        } else if args.contains(UITestRuntime.loginCredentialsArgument) {
            seedCredentialsStep(mode: .signIn, telegram: true)
        }
    }

    private func seedCredentialsStep(mode: Mode, telegram: Bool) {
        let base = ServerProbe.normalizeBaseURL("https://cloud.example.com")
            ?? URL(string: "https://cloud.example.com")!
        confirmedBaseURL = base
        serverURL = base.absoluteString
        openSignup = true
        telegramAppLogin = telegram
        self.mode = mode
        step = .credentials
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
