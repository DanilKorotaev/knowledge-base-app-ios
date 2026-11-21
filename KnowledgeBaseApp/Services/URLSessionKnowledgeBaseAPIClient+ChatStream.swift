import Foundation

extension URLSessionKnowledgeBaseAPIClient {
    /// Cursor + KB sync can exceed the default 60s before the first SSE byte.
    private static let sseRequestTimeout: TimeInterval = 600

    private static func applySSETimeout(to request: inout URLRequest) {
        request.timeoutInterval = sseRequestTimeout
    }

    func streamTextMessage(
        sessionId: String,
        text: String,
        useKnowledgeBase: Bool
    ) async throws -> AsyncThrowingStream<AssistantStreamEvent, Error> {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return AsyncThrowingStream { $0.finish() }
        }

        let url = baseURL
            .appendingPathComponent("api")
            .appendingPathComponent("sessions")
            .appendingPathComponent(sessionId)
            .appendingPathComponent("messages")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("text/event-stream, "
            + "application/json;q=0.9", forHTTPHeaderField: "Accept")

        struct Body: Encodable {
            let content: String
            let useKnowledgeBase: Bool

            enum CodingKeys: String, CodingKey {
                case content
                case useKnowledgeBase = "use_knowledge_base"
            }
        }

        request.httpBody = try JSONEncoder()
            .encode(
                Body(content: trimmed, useKnowledgeBase: useKnowledgeBase)
            )
        Self.applySSETimeout(to: &request)

        let (bytes, http) = try await transport.bytes(for: request)
        guard (200 ... 299).contains(http.statusCode) else {
            let errData = try await collectAsyncBytes(bytes)
            throw KnowledgeBaseAPIError.invalidResponse(
                statusCode: http.statusCode,
                apiMessage: KBAppAPIErrorMessage.parse(from: errData)
            )
        }

        let mime = http.value(forHTTPHeaderField: "Content-Type")?
            .lowercased() ?? ""
        if mime.contains("text/event-stream") {
            return streamAssistantChunksFromSSE(bytes: bytes)
        }

        let data = try await collectAsyncBytes(bytes)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        struct Envelope: Codable {
            let messages: [KBMessage]?
        }

        var messages: [KBMessage]
        if let env = try? decoder.decode(Envelope.self, from: data),
            let decoded = env.messages {
            messages = decoded
        } else if let list = try? decoder.decode([KBMessage].self, from: data) {
            messages = list
        } else {
            messages = try await messagesFromPostResponse(
                data: data,
                sessionId: sessionId
            )
        }

        guard let assistant = messages
            .last(where: { $0.role == .assistant }) else {
            return AsyncThrowingStream { $0.finish() }
        }
        return streamAssistantByWord(assistant.content)
    }

    func streamVoiceMessage(
        sessionId: String,
        audioFileURL: URL,
        text: String,
        useKnowledgeBase: Bool
    ) async throws -> AsyncThrowingStream<AssistantStreamEvent, Error> {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return AsyncThrowingStream { $0.finish() }
        }

        let url = baseURL
            .appendingPathComponent("api")
            .appendingPathComponent("sessions")
            .appendingPathComponent(sessionId)
            .appendingPathComponent("messages")
            .appendingPathComponent("voice")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"

        let boundary = "Boundary-\(UUID().uuidString)"
        request.setValue("multipart/form-data; "
            + "boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.setValue("text/event-stream, "
            + "application/json;q=0.9", forHTTPHeaderField: "Accept")

        let fileData = try Data(contentsOf: audioFileURL)
        request.httpBody = Self.multipartVoiceMessageBody(
            boundary: boundary,
            content: trimmed,
            useKnowledgeBase: useKnowledgeBase,
            fileData: fileData,
            filename: audioFileURL.lastPathComponent
        )
        Self.applySSETimeout(to: &request)

        let (bytes, http) = try await transport.bytes(for: request)
        guard (200 ... 299).contains(http.statusCode) else {
            let errData = try await collectAsyncBytes(bytes)
            throw KnowledgeBaseAPIError.invalidResponse(
                statusCode: http.statusCode,
                apiMessage: KBAppAPIErrorMessage.parse(from: errData)
            )
        }

        let mime = http.value(forHTTPHeaderField: "Content-Type")?
            .lowercased() ?? ""
        if mime.contains("text/event-stream") {
            return streamAssistantChunksFromSSE(bytes: bytes)
        }

        let data = try await collectAsyncBytes(bytes)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        struct Envelope: Codable {
            let messages: [KBMessage]?
        }

        var messages: [KBMessage]
        if let env = try? decoder.decode(Envelope.self, from: data),
            let decoded = env.messages {
            messages = decoded
        } else if let list = try? decoder.decode([KBMessage].self, from: data) {
            messages = list
        } else {
            messages = try await messagesFromPostResponse(
                data: data,
                sessionId: sessionId
            )
        }

        guard let assistant = messages
            .last(where: { $0.role == .assistant }) else {
            return AsyncThrowingStream { $0.finish() }
        }
        return streamAssistantByWord(assistant.content)
    }

    func streamComposedMessage(
        sessionId: String,
        draft: ChatComposerDraft,
        useKnowledgeBase: Bool
    ) async throws -> AsyncThrowingStream<AssistantStreamEvent, Error> {
        guard draft.canSend else {
            return AsyncThrowingStream { $0.finish() }
        }

        let url = baseURL
            .appendingPathComponent("api")
            .appendingPathComponent("sessions")
            .appendingPathComponent(sessionId)
            .appendingPathComponent("messages")
            .appendingPathComponent("compose")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"

        let boundary = "Boundary-\(UUID().uuidString)"
        request.setValue("multipart/form-data; "
            + "boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.setValue("text/event-stream, "
            + "application/json;q=0.9", forHTTPHeaderField: "Accept")

        request.httpBody = try Self.multipartComposeBody(
            boundary: boundary,
            draft: draft,
            useKnowledgeBase: useKnowledgeBase
        )
        Self.applySSETimeout(to: &request)

        let (bytes, http) = try await transport.bytes(for: request)
        guard (200 ... 299).contains(http.statusCode) else {
            let errData = try await collectAsyncBytes(bytes)
            throw KnowledgeBaseAPIError.invalidResponse(
                statusCode: http.statusCode,
                apiMessage: KBAppAPIErrorMessage.parse(from: errData)
            )
        }

        let mime = http.value(forHTTPHeaderField: "Content-Type")?
            .lowercased() ?? ""
        if mime.contains("text/event-stream") {
            return streamAssistantChunksFromSSE(bytes: bytes)
        }

        let data = try await collectAsyncBytes(bytes)
        return try await composedJSONStream(data: data, sessionId: sessionId)
    }

    private func composedJSONStream(
        data: Data,
        sessionId: String
    ) async throws -> AsyncThrowingStream<AssistantStreamEvent, Error> {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        struct Envelope: Decodable {
            let messages: [KBMessage]?
            let userMessageAcked: ChatSSEUserMessageAck?

            enum CodingKeys: String, CodingKey {
                case messages
                case userMessageAcked = "user_message_acked"
            }
        }

        var ackEvent: AssistantStreamEvent?
        var messages: [KBMessage]
        if let env = try? decoder.decode(Envelope.self, from: data),
            let decoded = env.messages {
            messages = decoded
            if let ack = env.userMessageAcked {
                ackEvent = .userMessageAcked(
                    messageId: String(ack.messageId),
                    clientMessageId: ack.clientMessageId
                )
            }
        } else if let list = try? decoder.decode([KBMessage].self, from: data) {
            messages = list
        } else {
            messages = try await messagesFromPostResponse(
                data: data,
                sessionId: sessionId
            )
        }

        guard let assistant = messages
            .last(where: { $0.role == .assistant }) else {
            if let ackEvent {
                return AsyncThrowingStream { continuation in
                    continuation.yield(ackEvent)
                    continuation.finish()
                }
            }
            return AsyncThrowingStream { $0.finish() }
        }
        let wordStream = streamAssistantByWord(assistant.content)
        guard let ackEvent else { return wordStream }
        return AsyncThrowingStream { continuation in
            continuation.yield(ackEvent)
            Task {
                do {
                    for try await event in wordStream {
                        continuation.yield(event)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
        }
    }

    private func collectAsyncBytes(_ bytes: URLSession.AsyncBytes) async throws
        -> Data {
        var data = Data()
        for try await byte in bytes {
            data.append(byte)
        }
        return data
    }

    private func streamAssistantByWord(_ full: String)
        -> AsyncThrowingStream<AssistantStreamEvent, Error> {
        let parts = full.components(separatedBy: " ")
        return AsyncThrowingStream { continuation in
            Task {
                for (index, part) in parts.enumerated() {
                    let chunk = index == 0 ? part : " " + part
                    continuation.yield(.delta(chunk))
                    try? await Task.sleep(nanoseconds: 8_000_000)
                }
                continuation.finish()
            }
        }
    }

    /// Разбор SSE по границам `\n\n` после нормализации `\r\n` → `\n` (иначе `\r\n\r\n` не даёт пары LF-LF в сырых байтах).
    /// `AsyncBytes.lines` здесь не подходит: пустые строки между событиями часто опускаются, и несколько `data:` сливаются в один блок.
    private func streamAssistantChunksFromSSE(
        bytes: URLSession.AsyncBytes
    ) -> AsyncThrowingStream<AssistantStreamEvent, Error> {
        AsyncThrowingStream { continuation in
            Task {
                do {
                    try await self
                        .consumeSSE(bytes: bytes, continuation: continuation)
                } catch {
                    continuation.finish(throwing: error)
                }
            }
        }
    }

    private func consumeSSE(
        bytes: URLSession.AsyncBytes,
        continuation: AsyncThrowingStream<AssistantStreamEvent, Error>
            .Continuation
    ) async throws {
        var pending = Data()
        var sawDoneEvent = false
        for try await byte in bytes {
            if byte == 10, pending.last == 13 {
                pending[pending.count - 1] = 10
            } else {
                pending.append(byte)
            }
            while let range = pending.range(of: Data([10, 10])) {
                let eventBytes = pending[..<range.lowerBound]
                pending = Data(pending[range.upperBound...])
                guard let block = String(
                    bytes: eventBytes,
                    encoding: .utf8
                ) else { continue }
                guard let payload = SSEventParser
                    .dataPayload(fromSingleEventBlock: block) else {
                    continue
                }
                if Self
                    .handleSSEChatPayload(payload, continuation: continuation) {
                    sawDoneEvent = true
                    break
                }
            }
            if sawDoneEvent { break }
        }
        if !sawDoneEvent, !pending.isEmpty {
            sawDoneEvent = Self
                .finishSSETail(pending, continuation: continuation)
        }
        if !sawDoneEvent {
            continuation.finish()
        }
    }

    private static func finishSSETail(
        _ pending: Data,
        continuation: AsyncThrowingStream<AssistantStreamEvent, Error>
            .Continuation
    ) -> Bool {
        guard let block = String(bytes: pending, encoding: .utf8),
              let payload = SSEventParser
                  .dataPayload(fromSingleEventBlock: block)
        else {
            return false
        }
        return handleSSEChatPayload(payload, continuation: continuation)
    }

    /// - Returns: `true` if the stream ended with `done` (continuation already finished).
    private static func handleSSEChatPayload(
        _ payload: String,
        continuation: AsyncThrowingStream<AssistantStreamEvent, Error>
            .Continuation
    ) -> Bool {
        let trimmed = payload.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        if let jsonData = trimmed.data(using: .utf8),
           let evt = try? JSONDecoder()
               .decode(ChatSSEEvent.self, from: jsonData) {
            if let err = evt.error, !err.isEmpty {
                continuation.finish(
                    throwing: KnowledgeBaseAPIError
                        .invalidResponse(statusCode: -1, apiMessage: err)
                )
                return true
            }
            if let ack = evt.userMessageAcked {
                continuation.yield(
                    .userMessageAcked(
                        messageId: String(ack.messageId),
                        clientMessageId: ack.clientMessageId
                    )
                )
                return false
            }
            if evt.status != nil {
                return false
            }
            if let activity = evt.activity, !activity.isEmpty,
               let label = evt.label, !label.isEmpty {
                continuation.yield(.activity(label: label))
                return false
            }
            if let delta = evt.delta, !delta.isEmpty {
                continuation.yield(.delta(delta))
            }
            if evt.done == true {
                continuation.finish()
                return true
            }
            return false
        }
        continuation.yield(.delta(trimmed))
        return false
    }
}
