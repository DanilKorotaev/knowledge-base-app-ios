import Foundation

// MARK: - Changed files (KB App API)

extension URLSessionKnowledgeBaseAPIClient: FilesAPIClientProtocol {
    func fetchChangedFiles(sessionId: String?) async throws -> [KBChangedFile] {
        var components = URLComponents(
            url: baseURL.appendingPathComponent("api/files/changes"),
            resolvingAgainstBaseURL: false
        )
        if let sessionId, !sessionId.isEmpty {
            components?.queryItems
                = [URLQueryItem(name: "session_id", value: sessionId)]
        }
        guard let url = components?.url else {
            throw FilesAPIError.decodingFailed
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        let data = try await performFilesData(request)

        let decoder = JSONDecoder()

        struct Page: Codable {
            let items: [KBChangedFile]?
            let files: [KBChangedFile]?
            let changes: [KBChangedFile]?
        }

        if let list = try? decoder.decode([KBChangedFile].self, from: data) {
            return list
        }
        if let page = try? decoder.decode(Page.self, from: data) {
            return page.items ?? page.files ?? page.changes ?? []
        }
        throw FilesAPIError.decodingFailed
    }

    func revertFile(id: String) async throws {
        let url = baseURL.appendingPathComponent("api/files/revert")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        struct Body: Encodable {
            let fileId: String

            enum CodingKeys: String, CodingKey {
                case fileId = "file_id"
            }
        }

        request.httpBody = try JSONEncoder().encode(Body(fileId: id))

        _ = try await performFilesData(request)
    }

    func createOpenLink(fileId: String) async throws -> KBFileOpenLink {
        let url = baseURL.appendingPathComponent("api/files/open-link")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        struct Body: Encodable {
            let fileId: String

            enum CodingKeys: String, CodingKey {
                case fileId = "file_id"
            }
        }

        request.httpBody = try JSONEncoder().encode(Body(fileId: fileId))
        let data = try await performFilesData(request)
        do {
            return try JSONDecoder().decode(KBFileOpenLink.self, from: data)
        } catch {
            throw FilesAPIError.decodingFailed
        }
    }
}

// MARK: - Attachment file download (authenticated)

extension URLSessionKnowledgeBaseAPIClient: KBAttachmentLoaderProtocol {
    func absoluteURL(for downloadPath: String) -> URL? {
        if downloadPath.hasPrefix("http://")
            || downloadPath.hasPrefix("https://") {
            return URL(string: downloadPath)
        }
        var trimmed = downloadPath
        if trimmed.hasPrefix("/") {
            trimmed.removeFirst()
        }
        return baseURL.appendingPathComponent(trimmed)
    }

    func fetchData(from downloadPath: String) async throws -> Data {
        guard let url = absoluteURL(for: downloadPath) else {
            throw KnowledgeBaseAPIError.missingBaseURL
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        return try await performData(request)
    }
}

extension URLSessionKnowledgeBaseAPIClient {
    func performData(_ request: URLRequest) async throws -> Data {
        let (data, response) = try await transport.data(for: request)
        try ensureSuccessHTTP(response, data: data)
        return data
    }

    func performFilesData(_ request: URLRequest) async throws -> Data {
        let (data, response) = try await transport.data(for: request)
        try ensureSuccessFiles(response, data: data)
        return data
    }

    func ensureSuccessHTTP(_ response: URLResponse, data: Data) throws {
        guard let http = response as? HTTPURLResponse else {
            throw KnowledgeBaseAPIError
                .invalidResponse(statusCode: -1, apiMessage: nil)
        }
        guard (200 ... 299).contains(http.statusCode) else {
            throw KnowledgeBaseAPIError.invalidResponse(
                statusCode: http.statusCode,
                apiMessage: KBAppAPIErrorMessage.parse(from: data)
            )
        }
    }

    func ensureSuccessFiles(_ response: URLResponse, data: Data) throws {
        guard let http = response as? HTTPURLResponse else {
            throw FilesAPIError.invalidResponse(statusCode: -1, apiMessage: nil)
        }
        guard (200 ... 299).contains(http.statusCode) else {
            throw FilesAPIError.invalidResponse(
                statusCode: http.statusCode,
                apiMessage: KBAppAPIErrorMessage.parse(from: data)
            )
        }
    }
}
