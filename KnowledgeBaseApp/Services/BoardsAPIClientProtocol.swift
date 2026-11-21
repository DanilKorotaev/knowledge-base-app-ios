import Foundation

struct BoardPeriodQuery: Equatable, Sendable {
    var period: String?
    var dateFrom: String?
    var dateTo: String?

    static let all = BoardPeriodQuery(period: nil, dateFrom: nil, dateTo: nil)

    var hasFilter: Bool {
        if let period, !period.isEmpty, period != "all" { return true }
        if let dateFrom, !dateFrom.isEmpty { return true }
        if let dateTo, !dateTo.isEmpty { return true }
        return false
    }
}

protocol BoardsAPIClientProtocol: Sendable {
    func fetchBoards() async throws -> [KBBoard]
    func fetchBoard(id: String, query: BoardPeriodQuery) async throws
        -> KBBoardDetail
    func refreshBoard(id: String, query: BoardPeriodQuery) async throws
        -> KBBoardDetail
    func cancelQueryJob(id: String) async throws
    func reorderBoards(orderedIds: [String]) async throws -> [KBBoard]
    func fetchArchivedBoards() async throws -> [KBBoard]
    func archiveBoard(id: String) async throws -> KBBoard
    func restoreBoard(id: String) async throws -> KBBoard
    func fetchPresets() async throws -> [KBBoardPreset]
    func installPreset(id: String) async throws -> KBBoardDetail
    func uninstallPreset(id: String) async throws
}

extension BoardsAPIClientProtocol {
    func fetchBoard(id: String, period: String? = nil) async throws
        -> KBBoardDetail {
        try await fetchBoard(
            id: id,
            query: BoardPeriodQuery(period: period, dateFrom: nil, dateTo: nil)
        )
    }

    func refreshBoard(id: String, period: String? = nil) async throws
        -> KBBoardDetail {
        try await refreshBoard(
            id: id,
            query: BoardPeriodQuery(period: period, dateFrom: nil, dateTo: nil)
        )
    }

    func cancelQueryJob(id: String) async throws {
        throw BoardsAPIError.invalidResponse(
            statusCode: 501,
            apiMessage: "cancel not supported"
        )
    }

    func reorderBoards(orderedIds: [String]) async throws -> [KBBoard] {
        _ = orderedIds
        throw BoardsAPIError.invalidResponse(
            statusCode: 501,
            apiMessage: "reorder not supported"
        )
    }

    func fetchArchivedBoards() async throws -> [KBBoard] {
        throw BoardsAPIError.invalidResponse(
            statusCode: 501,
            apiMessage: "archive not supported"
        )
    }

    func archiveBoard(id: String) async throws -> KBBoard {
        _ = id
        throw BoardsAPIError.invalidResponse(
            statusCode: 501,
            apiMessage: "archive not supported"
        )
    }

    func restoreBoard(id: String) async throws -> KBBoard {
        _ = id
        throw BoardsAPIError.invalidResponse(
            statusCode: 501,
            apiMessage: "archive not supported"
        )
    }

    func fetchPresets() async throws -> [KBBoardPreset] {
        []
    }

    func installPreset(id: String) async throws -> KBBoardDetail {
        _ = id
        throw BoardsAPIError.invalidResponse(
            statusCode: 501,
            apiMessage: "presets not supported"
        )
    }

    func uninstallPreset(id: String) async throws {
        _ = id
        throw BoardsAPIError.invalidResponse(
            statusCode: 501,
            apiMessage: "presets not supported"
        )
    }
}

enum BoardsAPIError: Error, Equatable {
    case missingBaseURL
    case notFound
    case invalidResponse(statusCode: Int, apiMessage: String? = nil)
    case decodingFailed
}

/// Demo boards when no API base URL is configured.
final class StubBoardsAPIClient: BoardsAPIClientProtocol, @unchecked Sendable {
    private let lock = NSLock()
    private var archivedIds: Set<String> = []

    func fetchBoards() async throws -> [KBBoard] {
        let archived = lockedArchivedIds()
        return DemoBoardsCatalog.boards()
            .filter { !archived.contains($0.id) }
            .sorted { $0.sortOrder < $1.sortOrder }
    }

    func fetchBoard(id: String, query: BoardPeriodQuery) async throws
        -> KBBoardDetail {
        _ = query
        if lockedArchivedIds().contains(id) {
            throw BoardsAPIError.notFound
        }
        guard let detail = DemoBoardsCatalog.detail(id: id) else {
            throw BoardsAPIError.notFound
        }
        return detail
    }

    func refreshBoard(id: String, query: BoardPeriodQuery) async throws
        -> KBBoardDetail {
        try await fetchBoard(id: id, query: query)
    }

    func cancelQueryJob(id: String) async throws {
        _ = id
    }

    func reorderBoards(orderedIds: [String]) async throws -> [KBBoard] {
        let archived = lockedArchivedIds()
        let byId = Dictionary(
            uniqueKeysWithValues: DemoBoardsCatalog.boards().map { ($0.id, $0) }
        )
        return orderedIds.compactMap { id in
            guard !archived.contains(id) else { return nil }
            return byId[id]
        }
    }

    func fetchArchivedBoards() async throws -> [KBBoard] {
        let archived = lockedArchivedIds()
        return DemoBoardsCatalog.boards()
            .filter { archived.contains($0.id) }
            .map { board in
                KBBoard(
                    id: board.id,
                    title: board.title,
                    subtitle: board.subtitle,
                    icon: board.icon,
                    kind: board.kind,
                    sortOrder: board.sortOrder,
                    enabled: false,
                    listCell: board.listCell,
                    renderedAt: board.renderedAt,
                    periodUi: board.periodUi
                )
            }
            .sorted {
                $0.title.localizedCaseInsensitiveCompare($1.title) ==
                    .orderedAscending
            }
    }

    func archiveBoard(id: String) async throws -> KBBoard {
        guard let board = DemoBoardsCatalog.boards()
            .first(where: { $0.id == id }) else {
            throw BoardsAPIError.notFound
        }
        lock.lock()
        archivedIds.insert(id)
        lock.unlock()
        return KBBoard(
            id: board.id,
            title: board.title,
            subtitle: board.subtitle,
            icon: board.icon,
            kind: board.kind,
            sortOrder: board.sortOrder,
            enabled: false,
            listCell: board.listCell,
            renderedAt: board.renderedAt,
            periodUi: board.periodUi
        )
    }

    func restoreBoard(id: String) async throws -> KBBoard {
        guard let board = DemoBoardsCatalog.boards()
            .first(where: { $0.id == id }) else {
            throw BoardsAPIError.notFound
        }
        lock.lock()
        archivedIds.remove(id)
        lock.unlock()
        return board
    }

    func fetchPresets() async throws -> [KBBoardPreset] {
        []
    }

    func installPreset(id: String) async throws -> KBBoardDetail {
        _ = id
        throw BoardsAPIError.notFound
    }

    func uninstallPreset(id: String) async throws {
        _ = id
    }

    private func lockedArchivedIds() -> Set<String> {
        lock.lock()
        defer { lock.unlock() }
        return archivedIds
    }
}

/// Remote boards client. On **404** for the list endpoint, falls back to `DemoBoardsCatalog`
/// so the Overview tab works before the backend ships.
final class URLSessionBoardsAPIClient:
    BoardsAPIClientProtocol, @unchecked Sendable {
    private let fallbackBaseURL: URL
    private let transport: KBHTTPTransport
    private let useDemoFallback: Bool

    private var baseURL: URL {
        AppConfiguration.url(for: AppConfiguration.Keys.apiBaseURL)
            ?? fallbackBaseURL
    }

    init(
        baseURL: URL,
        authToken: String?,
        urlSession: URLSession = .shared,
        useDemoFallback: Bool = true
    ) {
        self.fallbackBaseURL = baseURL
        self.transport
            = KBHTTPTransport(authToken: authToken, urlSession: urlSession)
        self.useDemoFallback = useDemoFallback
    }

    convenience init?() {
        guard let base = AppConfiguration
            .url(for: AppConfiguration.Keys.apiBaseURL) else { return nil }
        let token = AppConfiguration
            .string(for: AppConfiguration.Keys.authToken)
        self.init(baseURL: base, authToken: token)
    }

    func fetchBoards() async throws -> [KBBoard] {
        let url = baseURL.appendingPathComponent("api/boards")
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        do {
            let data = try await performData(request)
            guard let decoded = try? JSONDecoder()
                .decode(KBBoardsListResponse.self, from: data) else {
                throw BoardsAPIError.decodingFailed
            }
            return decoded.boards
                .filter(\.enabled)
                .sorted { $0.sortOrder < $1.sortOrder }
        } catch let error as BoardsAPIError {
            if case .invalidResponse(let code, _)
                = error, code == 404, useDemoFallback {
                return DemoBoardsCatalog.boards()
                    .sorted { $0.sortOrder < $1.sortOrder }
            }
            throw error
        }
    }

    func fetchBoard(id: String, query: BoardPeriodQuery) async throws
        -> KBBoardDetail {
        let url = boardURL(id: id, query: query, refresh: false)
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        do {
            let data = try await performData(request)
            guard let decoded = try? JSONDecoder()
                .decode(KBBoardDetail.self, from: data) else {
                throw BoardsAPIError.decodingFailed
            }
            return decoded
        } catch let error as BoardsAPIError {
            if case .invalidResponse(let code, _) = error, code == 404 {
                if useDemoFallback, let demo
                    = DemoBoardsCatalog.detail(id: id) {
                    return demo
                }
                throw BoardsAPIError.notFound
            }
            throw error
        }
    }

    func refreshBoard(id: String, query: BoardPeriodQuery) async throws
        -> KBBoardDetail {
        let url = boardURL(id: id, query: query, refresh: true)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        do {
            let data = try await performData(request)
            guard let decoded = try? JSONDecoder()
                .decode(KBBoardDetail.self, from: data) else {
                throw BoardsAPIError.decodingFailed
            }
            return decoded
        } catch let error as BoardsAPIError {
            if case .invalidResponse(let code, _) = error, code == 404 {
                return try await fetchBoard(id: id, query: query)
            }
            throw error
        }
    }

    func cancelQueryJob(id: String) async throws {
        let url = baseURL.appendingPathComponent("api/jobs/\(id)")
        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"
        _ = try await performData(request)
    }

    func reorderBoards(orderedIds: [String]) async throws -> [KBBoard] {
        let url = baseURL.appendingPathComponent("api/boards/order")
        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body = ["ordered_ids": orderedIds]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let data = try await performData(request)
        guard let decoded = try? JSONDecoder()
            .decode(KBBoardsListResponse.self, from: data) else {
            throw BoardsAPIError.decodingFailed
        }
        return decoded.boards
            .filter(\.enabled)
            .sorted { $0.sortOrder < $1.sortOrder }
    }

    func fetchArchivedBoards() async throws -> [KBBoard] {
        let url = baseURL.appendingPathComponent("api/boards/archived")
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        let data = try await performData(request)
        guard let decoded = try? JSONDecoder()
            .decode(KBBoardsListResponse.self, from: data) else {
            throw BoardsAPIError.decodingFailed
        }
        return decoded.boards.sorted {
            $0.title.localizedCaseInsensitiveCompare($1.title) ==
                .orderedAscending
        }
    }

    func archiveBoard(id: String) async throws -> KBBoard {
        try await postBoardLifecycle(id: id, action: "archive")
    }

    func restoreBoard(id: String) async throws -> KBBoard {
        try await postBoardLifecycle(id: id, action: "restore")
    }

    func fetchPresets() async throws -> [KBBoardPreset] {
        let url = baseURL.appendingPathComponent("api/boards/presets")
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        let data = try await performData(request)
        guard let decoded = try? JSONDecoder()
            .decode(KBBoardPresetsListResponse.self, from: data) else {
            throw BoardsAPIError.decodingFailed
        }
        return decoded.presets
    }

    func installPreset(id: String) async throws -> KBBoardDetail {
        let url = baseURL
            .appendingPathComponent("api/boards/presets")
            .appendingPathComponent(id)
            .appendingPathComponent("install")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        let data = try await performData(request)
        guard let decoded = try? JSONDecoder()
            .decode(KBBoardDetail.self, from: data) else {
            throw BoardsAPIError.decodingFailed
        }
        return decoded
    }

    func uninstallPreset(id: String) async throws {
        let url = baseURL
            .appendingPathComponent("api/boards/presets")
            .appendingPathComponent(id)
        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"
        _ = try await performData(request)
    }

    private func postBoardLifecycle(id: String, action: String) async throws
        -> KBBoard {
        let url = baseURL
            .appendingPathComponent("api/boards")
            .appendingPathComponent(id)
            .appendingPathComponent(action)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        let data = try await performData(request)
        struct Envelope: Decodable {
            let board: KBBoard
        }
        guard let decoded = try? JSONDecoder()
            .decode(Envelope.self, from: data) else {
            throw BoardsAPIError.decodingFailed
        }
        return decoded.board
    }

    private func boardURL(id: String, query: BoardPeriodQuery, refresh: Bool)
        -> URL {
        var url = baseURL.appendingPathComponent("api/boards/\(id)")
        if refresh {
            url = url.appendingPathComponent("refresh")
        }
        guard query.hasFilter else { return url }
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        var items: [URLQueryItem] = []
        if let period = query.period, !period.isEmpty, period != "all" {
            items.append(URLQueryItem(name: "period", value: period))
        }
        if let dateFrom = query.dateFrom, !dateFrom.isEmpty {
            items.append(URLQueryItem(name: "from", value: dateFrom))
        }
        if let dateTo = query.dateTo, !dateTo.isEmpty {
            items.append(URLQueryItem(name: "to", value: dateTo))
        }
        components?.queryItems = items.isEmpty ? nil : items
        return components?.url ?? url
    }

    private func performData(_ request: URLRequest) async throws -> Data {
        let (data, http) = try await transport.data(for: request)
        guard (200 ... 299).contains(http.statusCode) else {
            throw BoardsAPIError.invalidResponse(
                statusCode: http.statusCode,
                apiMessage: KBAppAPIErrorMessage.parse(from: data)
            )
        }
        return data
    }
}
