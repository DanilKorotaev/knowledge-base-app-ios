@testable import KnowledgeBaseApp
import XCTest

final class KnowledgeBaseAPIClientTests: XCTestCase {
    func testStubReturnsEmptySessionsWhenStoreHasNoSessions() async throws {
        let store = InMemoryKBStore(demoSession: false)
        let client = StubKnowledgeBaseAPIClient(store: store)
        let sessions = try await client.fetchSessions()
        XCTAssertTrue(sessions.isEmpty)
    }

    func testStubDefaultStoreIncludesDemoSession() async throws {
        let client = StubKnowledgeBaseAPIClient()
        let sessions = try await client.fetchSessions()
        XCTAssertEqual(sessions.count, 1)
        XCTAssertEqual(sessions.first?.id, "demo-session")
    }

    func testStubCreateSessionAppendsToStore() async throws {
        let store = InMemoryKBStore(demoSession: false)
        let client = StubKnowledgeBaseAPIClient(store: store)
        let created = try await client.createSession(title: "Alpha")
        XCTAssertEqual(created.title, "Alpha")
        let sessions = try await client.fetchSessions()
        XCTAssertEqual(sessions.count, 1)
        XCTAssertEqual(sessions.first?.title, "Alpha")
    }

    func testRemoteClientSuccessDecodesArray() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]

        let json = Data("""
        [{"id":"1","title":"One","message_count":2}]
        """.utf8)

        MockURLProtocol.requestHandler = { request in
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer tok")
            XCTAssertTrue(request.url?.path.hasSuffix("/api/sessions") == true)
            let response = try XCTUnwrap(HTTPURLResponse(
                url: try XCTUnwrap(request.url),
                statusCode: 200,
                httpVersion: nil,
                headerFields: nil
            ))
            return (response, json)
        }

        let base = URL(string: "https://kb.test")!
        let client = URLSessionKnowledgeBaseAPIClient(baseURL: base, authToken: "tok", urlSession: URLSession(configuration: config))
        let sessions = try await client.fetchSessions()

        XCTAssertEqual(sessions.count, 1)
        XCTAssertEqual(sessions[0].title, "One")
        MockURLProtocol.requestHandler = nil
    }

    func testRemoteClientNon2xxThrows() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]

        MockURLProtocol.requestHandler = { request in
            let response = try XCTUnwrap(HTTPURLResponse(
                url: try XCTUnwrap(request.url),
                statusCode: 503,
                httpVersion: nil,
                headerFields: nil
            ))
            return (response, Data())
        }

        let base = URL(string: "https://kb.test")!
        let client = URLSessionKnowledgeBaseAPIClient(baseURL: base, authToken: nil, urlSession: URLSession(configuration: config))

        do {
            _ = try await client.fetchSessions()
            XCTFail("expected error")
        } catch let error as KnowledgeBaseAPIError {
            if case let .invalidResponse(code, message) = error {
                XCTAssertEqual(code, 503)
                XCTAssertNil(message)
            } else {
                XCTFail("unexpected \(error)")
            }
        }

        MockURLProtocol.requestHandler = nil
    }

    func testKBChangedFileDecodesSnakeCaseJSON() throws {
        let json = Data("""
        {"id":"c1","path":"a.md","change_kind":"modified","before_text":null,"after_text":"# x"}
        """.utf8)
        let file = try JSONDecoder().decode(KBChangedFile.self, from: json)
        XCTAssertEqual(file.changeKind, "modified")
        XCTAssertEqual(file.afterText, "# x")
    }

    func testRemoteClientNon2xxDecodesErrorEnvelopeMessage() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]

        let body = Data("""
        {"error":{"code":"rate_limit","message":"Slow down","detail":null}}
        """.utf8)

        MockURLProtocol.requestHandler = { request in
            let response = try XCTUnwrap(HTTPURLResponse(
                url: try XCTUnwrap(request.url),
                statusCode: 429,
                httpVersion: nil,
                headerFields: nil
            ))
            return (response, body)
        }

        let base = URL(string: "https://kb.test")!
        let client = URLSessionKnowledgeBaseAPIClient(baseURL: base, authToken: nil, urlSession: URLSession(configuration: config))

        do {
            _ = try await client.fetchSessions()
            XCTFail("expected error")
        } catch let error as KnowledgeBaseAPIError {
            if case let .invalidResponse(code, message) = error {
                XCTAssertEqual(code, 429)
                XCTAssertEqual(message, "Slow down")
            } else {
                XCTFail("unexpected \(error)")
            }
        }

        MockURLProtocol.requestHandler = nil
    }

    func testTranscribeVoiceDecodesTranscriptionField() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]

        let payload = Data("""
        {"transcription":"Recognized phrase"}
        """.utf8)

        MockURLProtocol.requestHandler = { request in
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertTrue(request.url?.path.contains("/api/query/voice/transcribe") == true)
            let response = try XCTUnwrap(HTTPURLResponse(
                url: try XCTUnwrap(request.url),
                statusCode: 200,
                httpVersion: nil,
                headerFields: nil
            ))
            return (response, payload)
        }

        let temp = FileManager.default.temporaryDirectory.appendingPathComponent("asr-\(UUID().uuidString).m4a")
        try Data([0, 1, 2]).write(to: temp)
        defer { try? FileManager.default.removeItem(at: temp) }

        let base = URL(string: "https://kb.test")!
        let client = URLSessionKnowledgeBaseAPIClient(baseURL: base, authToken: "tok", urlSession: URLSession(configuration: config))
        let text = try await client.transcribeVoiceRecording(audioFileURL: temp, clientTranscriptionId: nil)
        XCTAssertEqual(text, "Recognized phrase")

        MockURLProtocol.requestHandler = nil
    }

    func testVoiceUploadDecodesTranscriptionField() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]

        let payload = Data("""
        {"messages":[{"id":"m1","role":"user","content":"voice","created_at":"2026-01-01T12:00:00Z"}],"transcription":"Hello from Whisper"}
        """.utf8)

        MockURLProtocol.requestHandler = { request in
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertTrue(request.url?.path.contains("/api/query/voice") == true)
            let response = try XCTUnwrap(HTTPURLResponse(
                url: try XCTUnwrap(request.url),
                statusCode: 200,
                httpVersion: nil,
                headerFields: nil
            ))
            return (response, payload)
        }

        let temp = FileManager.default.temporaryDirectory.appendingPathComponent("voice-\(UUID().uuidString).m4a")
        try Data([0, 1, 2]).write(to: temp)
        defer { try? FileManager.default.removeItem(at: temp) }

        let base = URL(string: "https://kb.test")!
        let client = URLSessionKnowledgeBaseAPIClient(baseURL: base, authToken: "tok", urlSession: URLSession(configuration: config))
        let result = try await client.sendVoiceRecording(
            sessionId: "demo-session",
            audioFileURL: temp,
            transcriptionHint: "",
            useKnowledgeBase: true
        )

        XCTAssertEqual(result.transcription, "Hello from Whisper")
        XCTAssertEqual(result.messages.count, 1)
        XCTAssertEqual(result.messages[0].content, "voice")

        MockURLProtocol.requestHandler = nil
    }
}

extension KnowledgeBaseAPIClientTests {
    func testStreamTextMessageParsesSSEDeltaEvents() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]

        let sse = Data("""
        data: {"delta":"Hi"}


        data: {"delta":"!"}


        data: {"done":true}


        """.utf8)

        MockURLProtocol.requestHandler = { request in
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertTrue(request.url?.path.hasSuffix("/api/sessions/s1/messages") == true)
            XCTAssertTrue(request.value(forHTTPHeaderField: "Accept")?.contains("text/event-stream") == true)
            let response = try XCTUnwrap(HTTPURLResponse(
                url: try XCTUnwrap(request.url),
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "text/event-stream; charset=utf-8"]
            ))
            return (response, sse)
        }

        let base = URL(string: "https://kb.test")!
        let client = URLSessionKnowledgeBaseAPIClient(baseURL: base, authToken: "tok", urlSession: URLSession(configuration: config))
        let stream = try await client.streamTextMessage(sessionId: "s1", text: "hello", useKnowledgeBase: true)

        var parts: [String] = []
        for try await event in stream {
            if case .delta(let chunk) = event {
                parts.append(chunk)
            }
        }

        XCTAssertEqual(parts, ["Hi", "!"])

        MockURLProtocol.requestHandler = nil
    }

    func testStreamTextMessageParsesSSEActivityEvents() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]

        let sse = Data("""
        data: {"activity":"tool","label":"Запускаю тесты…"}


        data: {"delta":"Hi"}


        data: {"done":true}


        """.utf8)

        MockURLProtocol.requestHandler = { request in
            let response = try XCTUnwrap(HTTPURLResponse(
                url: try XCTUnwrap(request.url),
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "text/event-stream; charset=utf-8"]
            ))
            return (response, sse)
        }

        let base = URL(string: "https://kb.test")!
        let client = URLSessionKnowledgeBaseAPIClient(baseURL: base, authToken: "tok", urlSession: URLSession(configuration: config))
        let stream = try await client.streamTextMessage(sessionId: "s1", text: "hello", useKnowledgeBase: true)

        var events: [AssistantStreamEvent] = []
        for try await event in stream {
            events.append(event)
        }

        XCTAssertEqual(events, [
            .activity(label: "Запускаю тесты…"),
            .delta("Hi")
        ])

        MockURLProtocol.requestHandler = nil
    }

    func testChatSSEEventDecodesActivityPayload() throws {
        let json = Data(#"{"activity":"tool","label":"Читаю README.md…"}"#.utf8)
        let event = try JSONDecoder().decode(ChatSSEEvent.self, from: json)
        XCTAssertEqual(event.activity, "tool")
        XCTAssertEqual(event.label, "Читаю README.md…")
    }

    func testChatSSEEventDecodesUserMessageAck() throws {
        let json = Data(#"{"user_message_acked":{"message_id":42,"client_message_id":"aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee"}}"#.utf8)
        let event = try JSONDecoder().decode(ChatSSEEvent.self, from: json)
        XCTAssertEqual(event.userMessageAcked?.messageId, 42)
        XCTAssertEqual(event.userMessageAcked?.clientMessageId, "aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee")
    }

    /// Серверы часто разделяют SSE-события `\r\n\r\n`; поиск только `\n\n` в сырых байтах их пропускает.
    func testStreamTextMessageParsesSSEWithCRLFLineEndings() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]

        let sse = Data("data: {\"delta\":\"Hi\"}\r\n\r\ndata: {\"delta\":\"!\"}\r\n\r\ndata: {\"done\":true}\r\n\r\n".utf8)

        MockURLProtocol.requestHandler = { request in
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertTrue(request.url?.path.hasSuffix("/api/sessions/s1/messages") == true)
            let response = try XCTUnwrap(HTTPURLResponse(
                url: try XCTUnwrap(request.url),
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "text/event-stream; charset=utf-8"]
            ))
            return (response, sse)
        }

        let base = URL(string: "https://kb.test")!
        let client = URLSessionKnowledgeBaseAPIClient(baseURL: base, authToken: "tok", urlSession: URLSession(configuration: config))
        let stream = try await client.streamTextMessage(sessionId: "s1", text: "hello", useKnowledgeBase: true)

        var parts: [String] = []
        for try await event in stream {
            if case .delta(let chunk) = event {
                parts.append(chunk)
            }
        }

        XCTAssertEqual(parts, ["Hi", "!"])

        MockURLProtocol.requestHandler = nil
    }

    func testStreamTextMessageJSONResponseYieldsWordChunks() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]

        let json = Data("""
        {"messages":[{"id":"a","role":"assistant","content":"One two","created_at":"2026-01-01T00:00:00Z"}]}
        """.utf8)

        MockURLProtocol.requestHandler = { request in
            XCTAssertEqual(request.httpMethod, "POST")
            let response = try XCTUnwrap(HTTPURLResponse(
                url: try XCTUnwrap(request.url),
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            ))
            return (response, json)
        }

        let base = URL(string: "https://kb.test")!
        let client = URLSessionKnowledgeBaseAPIClient(baseURL: base, authToken: nil, urlSession: URLSession(configuration: config))
        let stream = try await client.streamTextMessage(sessionId: "s1", text: "x", useKnowledgeBase: true)

        var accumulated = ""
        for try await event in stream {
            if case .delta(let chunk) = event {
                accumulated += chunk
            }
        }

        XCTAssertEqual(accumulated, "One two")

        MockURLProtocol.requestHandler = nil
    }

    func testStubDeleteSessionRemovesFromList() async throws {
        let store = InMemoryKBStore(demoSession: true)
        let client = StubKnowledgeBaseAPIClient(store: store)
        try await client.deleteSession(id: "demo-session")
        let sessions = try await client.fetchSessions()
        XCTAssertTrue(sessions.isEmpty)
    }

    func testStubUpdateSessionChangesTitle() async throws {
        let store = InMemoryKBStore(demoSession: true)
        let client = StubKnowledgeBaseAPIClient(store: store)
        let updated = try await client.updateSession(id: "demo-session", title: "Renamed")
        XCTAssertEqual(updated.title, "Renamed")
        let sessions = try await client.fetchSessions()
        XCTAssertEqual(sessions.first?.title, "Renamed")
    }

    func testRemoteDeleteSession() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]

        MockURLProtocol.requestHandler = { request in
            XCTAssertEqual(request.httpMethod, "DELETE")
            XCTAssertTrue(request.url?.path.hasSuffix("/api/sessions/42") == true)
            let response = try XCTUnwrap(HTTPURLResponse(
                url: try XCTUnwrap(request.url),
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            ))
            return (response, Data(#"{"success":true}"#.utf8))
        }

        let base = URL(string: "https://kb.test")!
        let client = URLSessionKnowledgeBaseAPIClient(baseURL: base, authToken: "tok", urlSession: URLSession(configuration: config))
        try await client.deleteSession(id: "42")
        MockURLProtocol.requestHandler = nil
    }

    func testRemotePatchSession() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]

        let json = Data("""
        {"session":{"id":"42","title":"New","message_count":0,"updated_at":"2026-06-01T12:00:00Z"}}
        """.utf8)

        MockURLProtocol.requestHandler = { request in
            XCTAssertEqual(request.httpMethod, "PATCH")
            XCTAssertTrue(request.url?.path.hasSuffix("/api/sessions/42") == true)
            let response = try XCTUnwrap(HTTPURLResponse(
                url: try XCTUnwrap(request.url),
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            ))
            return (response, json)
        }

        let base = URL(string: "https://kb.test")!
        let client = URLSessionKnowledgeBaseAPIClient(baseURL: base, authToken: "tok", urlSession: URLSession(configuration: config))
        let session = try await client.updateSession(id: "42", title: "New")
        XCTAssertEqual(session.title, "New")
        MockURLProtocol.requestHandler = nil
    }
}

// MARK: - Test URLProtocol

final class MockURLProtocol: URLProtocol {
    nonisolated(unsafe) static var requestHandler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let handler = MockURLProtocol.requestHandler else {
            client?.urlProtocol(
                self,
                didFailWithError: URLError(.badURL)
            )
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}
