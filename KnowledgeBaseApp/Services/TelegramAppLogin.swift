import AuthenticationServices
import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// Opens the server's Telegram login in the system auth sheet and reads the app return URL.
enum TelegramAppLogin {
    static let returnHost = "telegram-auth"

    /// Scheme registered by this build. A self-built app changes it in Info.plist;
    /// the server must use the same value in KB_APP_OIDC_APP_SCHEME.
    static var callbackScheme: String {
        let info = Bundle.main.infoDictionary
        let types = info?["CFBundleURLTypes"] as? [[String: Any]]
        for type in types ?? [] {
            let schemes = type["CFBundleURLSchemes"] as? [String]
            if let scheme = schemes?.first(where: { !$0.isEmpty }) {
                return scheme
            }
        }
        return "knowledgebase"
    }

    static func startURL(apiBase: URL) -> URL? {
        var components = URLComponents(
            url: apiBase.appendingPathComponent("api/auth/telegram/oidc/start"),
            resolvingAgainstBaseURL: false
        )
        components?.queryItems = [URLQueryItem(name: "client", value: "app")]
        return components?.url
    }

    enum Outcome: Equatable {
        case handoff(String)
        case cancelled
        case message(String)
    }

    static func interpret(
        callback url: URL?,
        error: Error?,
        scheme: String
    ) -> Outcome {
        if let authError = error as? ASWebAuthenticationSessionError,
           authError.code == .canceledLogin {
            return .cancelled
        }
        guard
            let url,
            url.scheme?.caseInsensitiveCompare(scheme) == .orderedSame,
            url.host?.caseInsensitiveCompare(returnHost) == .orderedSame
        else {
            return .message(String(localized: "auth.telegram_failed"))
        }
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems ?? []
        if let handoff = items.first(where: { $0.name == "handoff" })?.value,
           !handoff.isEmpty {
            return .handoff(handoff)
        }
        let code = items.first { $0.name == "error" }?.value
        return .message(message(for: code))
    }

    static func message(for code: String?) -> String {
        switch code {
        case "link":
            return String(localized: "auth.telegram_link_required")
        case "denied":
            return String(localized: "auth.telegram_denied")
        case "unavailable":
            return String(localized: "auth.telegram_unavailable")
        default:
            return String(localized: "auth.telegram_failed")
        }
    }
}

@MainActor
final class TelegramLoginSession: NSObject,
    ASWebAuthenticationPresentationContextProviding {
    private var session: ASWebAuthenticationSession?

    func start(url: URL, scheme: String) async -> TelegramAppLogin.Outcome {
        await withCheckedContinuation { continuation in
            let gate = NSLock()
            var resumed = false
            func finish(_ outcome: TelegramAppLogin.Outcome) {
                gate.lock()
                defer { gate.unlock() }
                guard !resumed else { return }
                resumed = true
                continuation.resume(returning: outcome)
            }

            let auth = ASWebAuthenticationSession(
                url: url,
                callbackURLScheme: scheme
            ) { callback, error in
                finish(TelegramAppLogin.interpret(
                    callback: callback,
                    error: error,
                    scheme: scheme
                ))
            }
            auth.presentationContextProvider = self
            auth.prefersEphemeralWebBrowserSession = true
            session = auth
            if !auth.start() {
                finish(.message(String(localized: "auth.telegram_failed")))
            }
        }
    }

    func presentationAnchor(for session: ASWebAuthenticationSession)
        -> ASPresentationAnchor {
        #if canImport(UIKit)
        let scenes = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
        let window = scenes.flatMap(\.windows).first { $0.isKeyWindow }
        if let window { return window }
        #endif
        return ASPresentationAnchor()
    }
}
