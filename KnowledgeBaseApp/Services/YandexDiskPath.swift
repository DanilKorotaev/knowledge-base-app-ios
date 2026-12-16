import Foundation

enum YandexDiskPath {
    static func parent(of path: String) -> String {
        let parts = path.split(separator: "/").dropLast()
        guard !parts.isEmpty else {
            return "/"
        }
        return "/" + parts.joined(separator: "/")
    }
}

enum YandexOAuthCallback {
    static func result(from callback: URL?) -> String {
        guard let callback else {
            return "error"
        }
        let items = URLComponents(
            url: callback,
            resolvingAgainstBaseURL: false
        )?.queryItems ?? []
        return items.first { $0.name == "yandex" }?.value ?? "error"
    }
}
