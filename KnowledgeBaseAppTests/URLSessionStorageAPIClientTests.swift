@testable import KnowledgeBaseApp
import XCTest

final class URLSessionStorageAPIClientTests: XCTestCase {
    private let base = URL(string: "https://kb.test")!

    override func tearDown() {
        MockURLProtocol.requestHandler = nil
        super.tearDown()
    }

    func testProvidersAndBindings() async throws {
        let client = try client(
            status: 200,
            body: Data("""
            {"yandex_disk":{"enabled":true}}
            """.utf8)
        )
        let providers = try await client.providers()
        XCTAssertTrue(providers.yandexDisk.enabled)

        MockURLProtocol.requestHandler = json(
            Data("""
            {"bindings":[{
              "id":7,"provider":"yandex_disk","status":"active",
              "remote_root":"/photos","meta":{"folder_chosen":true}
            }]}
            """.utf8)
        )
        let rows = try await client.bindings()
        XCTAssertEqual(rows.first?.remoteRoot, "/photos")
        XCTAssertEqual(rows.first?.folderChosen, true)
    }

    func testOAuthFoldersChooseAndSync() async throws {
        let client = try client(
            status: 200,
            body: Data("""
            {"authorize_url":"https://oauth.yandex.ru/authorize?x=1"}
            """.utf8)
        )
        let url = try await client.startYandexOAuth()
        XCTAssertEqual(url.host, "oauth.yandex.ru")

        MockURLProtocol.requestHandler = json(
            Data("""
            {"folders":[{"name":"pics","path":"/photos/pics"}]}
            """.utf8)
        ) { request in
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertTrue(
                request.url?.query?.contains("path=/photos") == true
            )
        }
        let folders = try await client.folders(bindingID: 7, path: "/photos")
        XCTAssertEqual(folders.first?.name, "pics")

        MockURLProtocol.requestHandler = json(
            Data("""
            {"binding":{
              "id":7,"provider":"yandex_disk","status":"active",
              "remote_root":"/photos","meta":{"folder_chosen":true}
            }}
            """.utf8)
        ) { request in
            XCTAssertEqual(request.httpMethod, "PATCH")
        }
        let chosen = try await client.chooseFolder(
            bindingID: 7,
            path: "/photos"
        )
        XCTAssertTrue(chosen.folderChosen)

        MockURLProtocol.requestHandler = json(
            Data("""
            {"downloaded":3,"skipped":1,"deleted":2}
            """.utf8)
        ) { request in
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(
                request.value(forHTTPHeaderField: "Authorization"),
                "Bearer tok"
            )
        }
        let synced = try await client.sync(bindingID: 7)
        XCTAssertEqual(synced.downloaded, 3)
        XCTAssertEqual(synced.deleted, 2)
    }

    func testCreateFolderAndDeleteBinding() async throws {
        let client = try client(status: 200, body: Data("{}".utf8))
        MockURLProtocol.requestHandler = json(
            Data("""
            {"path":"/photos","created":"/photos/Notes","folders":[],
             "binding":{
               "id":7,"provider":"yandex_disk","status":"active",
               "remote_root":"/photos/Notes","meta":{"folder_chosen":true}
             }}
            """.utf8)
        ) { request in
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertTrue(
                storageRequestBody(request).contains("\"select\":true")
            )
        }
        let created = try await client.createFolder(
            bindingID: 7,
            name: "Notes",
            parent: "/photos"
        )
        XCTAssertEqual(created.created, "/photos/Notes")

        MockURLProtocol.requestHandler = json(
            Data(#"{"deleted":true}"#.utf8)
        ) { request in
            XCTAssertEqual(request.httpMethod, "DELETE")
            XCTAssertTrue(
                request.url?.query?.contains("delete_local=true") == true
            )
        }
        try await client.deleteBinding(bindingID: 7, deleteLocal: true)
    }

    func testServerErrorKeepsMessage() async throws {
        let client = try client(
            status: 400,
            body: Data("""
            {"error":{"message":"Nope","code":"nope"}}
            """.utf8)
        )
        do {
            _ = try await client.providers()
            XCTFail("expected error")
        } catch let error as StorageAPIError {
            guard case let .invalidResponse(code, message) = error else {
                return XCTFail("unexpected \(error)")
            }
            XCTAssertEqual(code, 400)
            XCTAssertEqual(message, "Nope")
        }
    }

    func testBadJSONThrowsDecodingFailed() async throws {
        let client = try client(status: 200, body: Data("{".utf8))
        do {
            _ = try await client.providers()
            XCTFail("expected error")
        } catch let error as StorageAPIError {
            XCTAssertEqual(error, .decodingFailed)
        }
    }

    private func client(
        status: Int,
        body: Data
    ) throws -> URLSessionStorageAPIClient {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]
        MockURLProtocol.requestHandler = json(body, status: status)
        return URLSessionStorageAPIClient(
            baseURL: base,
            authToken: "tok",
            urlSession: URLSession(configuration: config)
        )
    }

    private func json(
        _ body: Data,
        status: Int = 200,
        check: ((URLRequest) -> Void)? = nil
    ) -> (URLRequest) throws -> (HTTPURLResponse, Data) {
        { request in
            check?(request)
            let response = try XCTUnwrap(HTTPURLResponse(
                url: try XCTUnwrap(request.url),
                statusCode: status,
                httpVersion: nil,
                headerFields: nil
            ))
            return (response, body)
        }
    }
}

private func storageRequestBody(_ request: URLRequest) -> String {
    if let data = request.httpBody, !data.isEmpty {
        return String(bytes: data, encoding: .utf8) ?? ""
    }
    guard let stream = request.httpBodyStream else { return "" }
    stream.open()
    defer { stream.close() }
    var data = Data()
    let size = 512
    var buffer = [UInt8](repeating: 0, count: size)
    while true {
        let count = storageReadChunk(&buffer, from: stream, size: size)
        if count <= 0 { break }
        data.append(buffer, count: count)
    }
    return String(bytes: data, encoding: .utf8) ?? ""
}

private func storageReadChunk(
    _ buffer: inout [UInt8],
    from stream: InputStream,
    size: Int
) -> Int {
    buffer.withUnsafeMutableBytes { raw in
        let bound = raw.bindMemory(to: UInt8.self)
        guard let pointer = bound.baseAddress else { return 0 }
        return stream.read(pointer, maxLength: size)
    }
}
