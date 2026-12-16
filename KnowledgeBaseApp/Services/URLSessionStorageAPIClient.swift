import Foundation

struct StorageProviders: Decodable, Equatable {
    struct Flag: Decodable, Equatable {
        var enabled: Bool
    }

    var yandexDisk: Flag

    enum CodingKeys: String, CodingKey {
        case yandexDisk = "yandex_disk"
    }
}

struct StorageBinding: Decodable, Equatable, Identifiable {
    struct Meta: Decodable, Equatable {
        var folderChosen: Bool?

        enum CodingKeys: String, CodingKey {
            case folderChosen = "folder_chosen"
        }
    }

    var id: Int
    var provider: String
    var status: String
    var remoteRoot: String
    var meta: Meta?

    var folderChosen: Bool { meta?.folderChosen == true }

    enum CodingKeys: String, CodingKey {
        case id, provider, status, meta
        case remoteRoot = "remote_root"
    }
}

struct DiskFolder: Decodable, Equatable, Identifiable {
    var name: String
    var path: String
    var id: String { path }
}

struct YandexSyncResult: Decodable, Equatable {
    var downloaded: Int
    var skipped: Int?
    var deleted: Int?
}

enum StorageAPIError: Error, Equatable {
    case missingBaseURL
    case invalidResponse(statusCode: Int, apiMessage: String? = nil)
    case decodingFailed
}

protocol YandexSettingsClient {
    func providers() async throws -> StorageProviders
    func bindings() async throws -> [StorageBinding]
    func startYandexOAuth() async throws -> URL
    func folders(bindingID: Int, path: String) async throws -> [DiskFolder]
    func chooseFolder(
        bindingID: Int,
        path: String
    ) async throws -> StorageBinding
    func sync(bindingID: Int) async throws -> YandexSyncResult
}

final class URLSessionStorageAPIClient: YandexSettingsClient,
    @unchecked Sendable {
    private let baseURL: URL
    private let transport: KBHTTPTransport

    init(
        baseURL: URL,
        authToken: String?,
        urlSession: URLSession = .shared
    ) {
        self.baseURL = baseURL
        self.transport = KBHTTPTransport(
            authToken: authToken,
            urlSession: urlSession
        )
    }

    convenience init?() {
        guard let base = AppConfiguration.url(
            for: AppConfiguration.Keys.apiBaseURL
        ) else {
            return nil
        }
        let token = AppConfiguration.string(
            for: AppConfiguration.Keys.authToken
        )
        self.init(baseURL: base, authToken: token)
    }

    func providers() async throws -> StorageProviders {
        try await get("api/storage/providers", as: StorageProviders.self)
    }

    func bindings() async throws -> [StorageBinding] {
        struct Body: Decodable { var bindings: [StorageBinding] }
        return try await get("api/storage/bindings", as: Body.self).bindings
    }

    func startYandexOAuth() async throws -> URL {
        struct Body: Decodable {
            var authorizeURL: URL
            enum CodingKeys: String, CodingKey {
                case authorizeURL = "authorize_url"
            }
        }
        return try await post(
            "api/storage/bindings/yandex/oauth/start",
            body: [:],
            as: Body.self
        ).authorizeURL
    }

    func folders(bindingID: Int, path: String) async throws -> [DiskFolder] {
        let root = baseURL.appendingPathComponent(
            "api/storage/bindings/\(bindingID)/folders"
        )
        var components = URLComponents(
            url: root,
            resolvingAgainstBaseURL: false
        )
        components?.queryItems = [URLQueryItem(name: "path", value: path)]
        guard let url = components?.url else {
            throw StorageAPIError.missingBaseURL
        }
        struct Body: Decodable { var folders: [DiskFolder] }
        return try await send(
            url: url,
            method: "GET",
            body: nil,
            as: Body.self
        ).folders
    }

    func chooseFolder(
        bindingID: Int,
        path: String
    ) async throws -> StorageBinding {
        struct Body: Decodable { var binding: StorageBinding }
        return try await patch(
            "api/storage/bindings/\(bindingID)",
            body: ["remote_root": path],
            as: Body.self
        ).binding
    }

    func sync(bindingID: Int) async throws -> YandexSyncResult {
        try await post(
            "api/storage/bindings/\(bindingID)/sync",
            body: [:],
            as: YandexSyncResult.self
        )
    }

    private func get<T: Decodable>(
        _ path: String,
        as type: T.Type
    ) async throws -> T {
        try await send(
            url: baseURL.appendingPathComponent(path),
            method: "GET",
            body: nil,
            as: type
        )
    }

    private func post<T: Decodable>(
        _ path: String,
        body: [String: String],
        as type: T.Type
    ) async throws -> T {
        try await send(
            url: baseURL.appendingPathComponent(path),
            method: "POST",
            body: try JSONEncoder().encode(body),
            as: type
        )
    }

    private func patch<T: Decodable>(
        _ path: String,
        body: [String: String],
        as type: T.Type
    ) async throws -> T {
        try await send(
            url: baseURL.appendingPathComponent(path),
            method: "PATCH",
            body: try JSONEncoder().encode(body),
            as: type
        )
    }

    private func send<T: Decodable>(
        url: URL,
        method: String,
        body: Data?,
        as type: T.Type
    ) async throws -> T {
        var request = URLRequest(url: url)
        request.httpMethod = method
        if let body {
            request.httpBody = body
            request.setValue(
                "application/json",
                forHTTPHeaderField: "Content-Type"
            )
        }
        let (data, http) = try await transport.data(for: request)
        guard (200 ..< 300).contains(http.statusCode) else {
            throw StorageAPIError.invalidResponse(
                statusCode: http.statusCode,
                apiMessage: KBAppAPIErrorMessage.parse(from: data)
            )
        }
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw StorageAPIError.decodingFailed
        }
    }
}
