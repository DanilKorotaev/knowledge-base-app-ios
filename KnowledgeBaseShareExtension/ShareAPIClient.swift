import Foundation

enum ShareAPIError: Error, Equatable {
    case missingConfiguration
    case invalidResponse(statusCode: Int)
    case decodingFailed
}

/// Minimal URLSession client for Share Extension (sessions + compose send). Avoids Alamofire / main-app logging stack.
final class ShareAPIClient: @unchecked Sendable {
    private let baseURL: URL
    private let authToken: String?
    private let urlSession: URLSession

    init(baseURL: URL, authToken: String?, urlSession: URLSession = .shared) {
        self.baseURL = baseURL
        self.authToken = authToken
        self.urlSession = urlSession
    }

    convenience init?() {
        guard let base = ShareConfiguration.apiBaseURL() else { return nil }
        self.init(baseURL: base, authToken: ShareConfiguration.authToken())
    }

    func fetchSessions() async throws -> [KBSession] {
        ShareFileLogger.info("fetchSessions start")
        var all: [KBSession] = []
        var page = 1
        let perPage = 100
        var total = Int.max

        while all.count < total {
            let batch
                = try await fetchSessionsPage(page: page, perPage: perPage)
            if page == 1 {
                total = batch.total
            }
            if batch.sessions.isEmpty { break }
            all.append(contentsOf: batch.sessions)
            page += 1
        }
        ShareFileLogger.info("fetchSessions done count=\(all.count)")
        return all
    }

    func createSession(title: String, useKnowledgeBase: Bool) async throws
        -> KBSession {
        ShareFileLogger.info("createSession "
            + "titleLen=\(title.count) useKB=\(useKnowledgeBase)")
        let url = baseURL.appendingPathComponent("api/sessions")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        applyAuth(to: &request)

        struct Body: Encodable {
            let title: String
            let useKnowledgeBase: Bool

            enum CodingKeys: String, CodingKey {
                case title
                case useKnowledgeBase = "use_knowledge_base"
            }
        }
        request.httpBody = try JSONEncoder()
            .encode(Body(title: title, useKnowledgeBase: useKnowledgeBase))

        let data = try await perform(request)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let session = try? decoder.decode(KBSession.self, from: data) {
            return session
        }
        struct Envelope: Codable { let session: KBSession? }
        if let env = try? decoder.decode(Envelope.self, from: data),
            let session = env.session {
            return session
        }
        throw ShareAPIError.decodingFailed
    }

    func fetchBoardDetailJSON(boardId: String) async throws -> Data {
        let url = baseURL
            .appendingPathComponent("api")
            .appendingPathComponent("boards")
            .appendingPathComponent(boardId)
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        applyAuth(to: &request)
        return try await perform(request)
    }

    /// GET Structured UI for a `remote_ui` destination (external hosts via API proxy).
    func fetchRemoteUIJSON(urlString: String) async throws -> Data {
        let absolute: URL
        if let url = URL(string: urlString), url.scheme != nil {
            absolute = url
        } else if urlString.hasPrefix("/"),
                  let url = URL(string: urlString, relativeTo: baseURL)?
                      .absoluteURL {
            absolute = url
        } else {
            absolute = baseURL.appendingPathComponent(urlString)
        }

        let requestURL: URL
        let apiHost = baseURL.host?.lowercased()
        let targetHost = absolute.host?.lowercased()
        if apiHost != nil, apiHost == targetHost {
            requestURL = absolute
        } else if absolute.scheme == nil || absolute.host == nil {
            requestURL = absolute
        } else {
            var components = URLComponents(
                url: baseURL.appendingPathComponent("api/remote-ui"),
                resolvingAgainstBaseURL: false
            )
            components?.queryItems
                = [URLQueryItem(name: "url", value: absolute.absoluteString)]
            guard let proxied = components?
                .url else { throw ShareAPIError.missingConfiguration }
            requestURL = proxied
        }

        var request = URLRequest(url: requestURL)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        applyAuth(to: &request)
        return try await perform(request)
    }

    /// Uploads compose payload and returns as soon as the server accepts the request (SSE headers).
    /// Does **not** wait for the assistant reply stream — disconnect is intentional; API keeps processing.
    func sendComposed(
        sessionId: String,
        draft: ChatComposerDraft,
        useKnowledgeBase: Bool
    ) async throws {
        guard draft.canSend else { return }

        ShareFileLogger.info(
            "sendComposed session=\(sessionId) "
                + "textLen=\(draft.text.count) "
                    + "attachments=\(draft.attachments.count) "
                + "useKB=\(useKnowledgeBase)"
        )

        let url = baseURL
            .appendingPathComponent("api")
            .appendingPathComponent("sessions")
            .appendingPathComponent(sessionId)
            .appendingPathComponent("messages")
            .appendingPathComponent("compose")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        // Upload can be large; reply stream must not block Share UI.
        request.timeoutInterval = 180
        applyAuth(to: &request)

        let boundary = "Boundary-\(UUID().uuidString)"
        request.setValue("multipart/form-data; "
            + "boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        // Prefer SSE so the server returns headers after persisting uploads and keeps work after disconnect.
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        request.httpBody = try multipartComposeBody(
            boundary: boundary,
            draft: draft,
            useKnowledgeBase: useKnowledgeBase
        )

        let (bytes, response) = try await urlSession.bytes(for: request)
        guard let http = response as? HTTPURLResponse else {
            ShareFileLogger.error("sendComposed missing HTTPURLResponse")
            throw ShareAPIError.invalidResponse(statusCode: -1)
        }
        guard (200 ... 299).contains(http.statusCode) else {
            ShareFileLogger.error("sendComposed "
                + "rejected status=\(http.statusCode)")
            throw ShareAPIError.invalidResponse(statusCode: http.statusCode)
        }

        ShareFileLogger
            .info("sendComposed accepted status=\(http.statusCode) "
                + "— cancelling SSE body wait")
        bytes.task.cancel()
    }

    // MARK: - Private

    private func fetchSessionsPage(page: Int, perPage: Int) async throws
        -> (sessions: [KBSession], total: Int) {
        guard var components = URLComponents(
            url: baseURL.appendingPathComponent("api/sessions"),
            resolvingAgainstBaseURL: false
        ) else {
            throw ShareAPIError.missingConfiguration
        }
        components.queryItems = [
            URLQueryItem(name: "page", value: String(page)),
            URLQueryItem(name: "per_page", value: String(perPage))
        ]
        guard let url = components
            .url else { throw ShareAPIError.missingConfiguration }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        applyAuth(to: &request)
        let data = try await perform(request)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let sessions = try? decoder.decode([KBSession].self, from: data) {
            return (sessions, sessions.count)
        }
        struct Payload: Codable {
            let items: [KBSession]?
            let sessions: [KBSession]?
            let total: Int?
        }
        let payload = try decoder.decode(Payload.self, from: data)
        let sessions = payload.items ?? payload.sessions ?? []
        return (sessions, payload.total ?? sessions.count)
    }

    private func perform(_ request: URLRequest) async throws -> Data {
        let (data, response) = try await urlSession.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw ShareAPIError.invalidResponse(statusCode: -1)
        }
        guard (200 ... 299).contains(http.statusCode) else {
            throw ShareAPIError.invalidResponse(statusCode: http.statusCode)
        }
        return data
    }

    private func applyAuth(to request: inout URLRequest) {
        if let authToken, !authToken.isEmpty {
            request.setValue("Bearer "
                + "\(authToken)", forHTTPHeaderField: "Authorization")
        }
    }

    private func multipartComposeBody(
        boundary: String,
        draft: ChatComposerDraft,
        useKnowledgeBase: Bool
    ) throws -> Data {
        var data = Data()
        let crlf = "\r\n"

        func appendField(name: String, value: String) {
            data.append(Data("--\(boundary)\(crlf)".utf8))
            data.append(Data(("Content-Disposition: form-data; "
                + "name=\"\(name)\"\(crlf)\(crlf)").utf8))
            data.append(Data("\(value)\(crlf)".utf8))
        }

        appendField(name: "content", value: draft.text)
        appendField(
            name: "use_knowledge_base",
            value: useKnowledgeBase ? "true" : "false"
        )
        if let clientMessageId = draft.clientMessageId,
            !clientMessageId.isEmpty {
            appendField(name: "client_message_id", value: clientMessageId)
        }

        for attachment in draft.attachments {
            let fileData = try Data(contentsOf: attachment.localURL)
            data.append(Data("--\(boundary)\(crlf)".utf8))
            data.append(
                Data(("Content-Disposition: "
                    + "form-data; name=\"files\"; "
                        + "filename=\"\(attachment.filename)\"\(crlf)").utf8)
            )
            data.append(Data(("Content-Type: "
                + "\(attachment.mimeType)\(crlf)\(crlf)").utf8))
            data.append(fileData)
            data.append(Data(crlf.utf8))
        }

        data.append(Data("--\(boundary)--\(crlf)".utf8))
        return data
    }
}
