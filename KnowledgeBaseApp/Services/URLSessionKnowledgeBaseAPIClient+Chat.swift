import Foundation

// MARK: - Chat (same transport as sessions)

extension URLSessionKnowledgeBaseAPIClient: ChatAPIClientProtocol {
    func fetchMessagesPage(
        sessionId: String,
        limit: Int,
        beforeMessageId: String?
    ) async throws -> KBMessagesPage {
        guard var components = URLComponents(
            url: baseURL
                .appendingPathComponent("api")
                .appendingPathComponent("sessions")
                .appendingPathComponent(sessionId)
                .appendingPathComponent("messages"),
            resolvingAgainstBaseURL: false
        ) else {
            throw KnowledgeBaseAPIError.missingBaseURL
        }
        var query: [URLQueryItem]
            = [URLQueryItem(name: "limit", value: String(limit))]
        if let beforeMessageId, !beforeMessageId.isEmpty {
            query.append(URLQueryItem(name: "before", value: beforeMessageId))
        }
        components.queryItems = query

        guard let requestURL = components
            .url else { throw KnowledgeBaseAPIError.missingBaseURL }
        var request = URLRequest(url: requestURL)
        request.httpMethod = "GET"
        let data = try await performData(request)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        if let page = try? decoder.decode(KBMessagesPage.self, from: data) {
            return clampMessagesPage(page, limit: limit)
        }

        struct LegacyEnvelope: Codable {
            let messages: [KBMessage]?
            let items: [KBMessage]?
            let total: Int?
            let hasMoreOlder: Bool?

            enum CodingKeys: String, CodingKey {
                case messages
                case items
                case total
                case hasMoreOlder = "has_more_older"
            }
        }
        if let legacy = try? decoder.decode(LegacyEnvelope.self, from: data) {
            let list = legacy.messages ?? legacy.items ?? []
            let page = KBMessagesPage(
                messages: list,
                total: legacy.total ?? list.count,
                hasMoreOlder: legacy.hasMoreOlder ?? (list.count > limit)
            )
            return clampMessagesPage(page, limit: limit)
        }
        if let list = try? decoder.decode([KBMessage].self, from: data) {
            let page = KBMessagesPage(
                messages: list,
                total: list.count,
                hasMoreOlder: list.count > limit
            )
            return clampMessagesPage(page, limit: limit)
        }
        throw KnowledgeBaseAPIError.decodingFailed
    }
    private func clampMessagesPage(_ page: KBMessagesPage, limit: Int)
        -> KBMessagesPage {
        guard page.messages.count > limit else { return page }
        let window = Array(page.messages.suffix(limit))
        return KBMessagesPage(
            messages: window,
            total: page.total,
            hasMoreOlder: true
        )
    }
    func messagesFromPostResponse(data: Data, sessionId: String) async throws
        -> [KBMessage] {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        struct Envelope: Codable {
            let messages: [KBMessage]?
        }
        if let env = try? decoder.decode(Envelope.self, from: data),
            let messages = env.messages {
            return messages
        }
        if let list = try? decoder.decode([KBMessage].self, from: data) {
            return list
        }
        return try await fetchMessagesPage(
            sessionId: sessionId,
            limit: 100,
            beforeMessageId: nil
        )
            .messages
    }
    func sendTextMessage(
        sessionId: String,
        text: String,
        useKnowledgeBase: Bool
    ) async throws -> [KBMessage] {
        let url = baseURL
            .appendingPathComponent("api")
            .appendingPathComponent("sessions")
            .appendingPathComponent(sessionId)
            .appendingPathComponent("messages")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        struct Body: Encodable {
            let content: String
            let useKnowledgeBase: Bool

            enum CodingKeys: String, CodingKey {
                case content
                case useKnowledgeBase = "use_knowledge_base"
            }
        }

        let encoder = JSONEncoder()
        request.httpBody = try encoder
            .encode(Body(content: text, useKnowledgeBase: useKnowledgeBase))

        let data = try await performData(request)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        struct Envelope: Codable {
            let messages: [KBMessage]?
        }

        if let env = try? decoder.decode(Envelope.self, from: data),
            let messages = env.messages {
            return messages
        }
        if let list = try? decoder.decode([KBMessage].self, from: data) {
            return list
        }
        return try await messagesFromPostResponse(
            data: data,
            sessionId: sessionId
        )
    }
    func sendAttachment(
        sessionId: String,
        fileURL: URL,
        filename: String,
        mimeType: String,
        useKnowledgeBase: Bool
    ) async throws -> [KBMessage] {
        let url = baseURL
            .appendingPathComponent("api")
            .appendingPathComponent("sessions")
            .appendingPathComponent(sessionId)
            .appendingPathComponent("attachments")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"

        let boundary = "Boundary-\(UUID().uuidString)"
        request.setValue("multipart/form-data; "
            + "boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        let fileData = try Data(contentsOf: fileURL)
        request.httpBody = Self.multipartAttachmentBody(
            boundary: boundary,
            fileData: fileData,
            filename: filename,
            mimeType: mimeType,
            useKnowledgeBase: useKnowledgeBase
        )

        let data = try await performData(request)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        struct Envelope: Codable {
            let messages: [KBMessage]?
        }

        if let env = try? decoder.decode(Envelope.self, from: data),
            let messages = env.messages {
            return messages
        }
        if let list = try? decoder.decode([KBMessage].self, from: data) {
            return list
        }
        return try await messagesFromPostResponse(
            data: data,
            sessionId: sessionId
        )
    }
    func transcribeVoiceRecording(
        audioFileURL: URL,
        clientTranscriptionId: String?
    ) async throws -> String {
        let url = baseURL
            .appendingPathComponent("api")
            .appendingPathComponent("query")
            .appendingPathComponent("voice")
            .appendingPathComponent("transcribe")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"

        let boundary = "Boundary-\(UUID().uuidString)"
        request.setValue("multipart/form-data; "
            + "boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        let fileData = try Data(contentsOf: audioFileURL)
        let filename = audioFileURL.lastPathComponent
        request.httpBody = Self.multipartTranscribeBody(
            boundary: boundary,
            fileData: fileData,
            filename: filename,
            clientTranscriptionId: clientTranscriptionId
        )

        let data = try await performData(request)

        struct Envelope: Codable {
            let transcription: String?
        }

        let decoder = JSONDecoder()
        if let env = try? decoder.decode(Envelope.self, from: data),
           let text = env.transcription?
               .trimmingCharacters(in: .whitespacesAndNewlines),
           !text.isEmpty {
            return text
        }
        throw KnowledgeBaseAPIError.invalidResponse(
            statusCode: 0,
            apiMessage: "Empty transcription in response"
        )
    }
    func sendVoiceRecording(
        sessionId: String,
        audioFileURL: URL,
        transcriptionHint: String,
        useKnowledgeBase: Bool
    ) async throws -> VoiceRecordingSendResult {
        let url = baseURL
            .appendingPathComponent("api")
            .appendingPathComponent("query")
            .appendingPathComponent("voice")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"

        let boundary = "Boundary-\(UUID().uuidString)"
        request.setValue("multipart/form-data; "
            + "boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        let fileData = try Data(contentsOf: audioFileURL)
        let filename = audioFileURL.lastPathComponent
        request.httpBody = Self.multipartVoiceQueryBody(
            boundary: boundary,
            fields: VoiceQueryFields(
                sessionId: sessionId,
                useKnowledgeBase: useKnowledgeBase,
                transcriptionHint: transcriptionHint
            ),
            fileData: fileData,
            filename: filename
        )

        let data = try await performData(request)

        return try await decodeVoiceRecordingResponse(
            data: data,
            sessionId: sessionId
        )
    }

    private func decodeVoiceRecordingResponse(
        data: Data,
        sessionId: String
    ) async throws -> VoiceRecordingSendResult {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        struct Envelope: Codable {
            let messages: [KBMessage]?
            let transcription: String?
        }

        if let env = try? decoder.decode(Envelope.self, from: data),
            let messages = env.messages {
            return VoiceRecordingSendResult(
                messages: messages,
                transcription: env.transcription
            )
        }
        if let list = try? decoder.decode([KBMessage].self, from: data) {
            return VoiceRecordingSendResult(messages: list, transcription: nil)
        }
        let fallback = try await messagesFromPostResponse(
            data: data,
            sessionId: sessionId
        )
        return VoiceRecordingSendResult(messages: fallback, transcription: nil)
    }

    static func multipartVoiceMessageBody(
        boundary: String,
        content: String,
        useKnowledgeBase: Bool,
        fileData: Data,
        filename: String
    ) -> Data {
        var data = Data()
        let crlf = "\r\n"
        let mime = "audio/mp4"

        data.append(Data("--\(boundary)\(crlf)".utf8))
        data.append(Data(("Content-Disposition: form-data; "
            + "name=\"content\"\(crlf)\(crlf)").utf8))
        data.append(Data("\(content)\(crlf)".utf8))

        data.append(Data("--\(boundary)\(crlf)".utf8))
        data.append(Data(("Content-Disposition: "
            + "form-data; name=\"use_knowledge_base\"\(crlf)\(crlf)").utf8))
        data.append(Data("\(useKnowledgeBase)\(crlf)".utf8))

        data.append(Data("--\(boundary)\(crlf)".utf8))
        data.append(
            Data(("Content-Disposition: "
                + "form-data; name=\"audio\"; "
                    + "filename=\"\(filename)\"\(crlf)").utf8)
        )
        data.append(Data("Content-Type: \(mime)\(crlf)\(crlf)".utf8))
        data.append(fileData)
        data.append(Data(crlf.utf8))
        data.append(Data("--\(boundary)--\(crlf)".utf8))
        return data
    }

    private static func multipartTranscribeBody(
        boundary: String,
        fileData: Data,
        filename: String,
        clientTranscriptionId: String? = nil
    ) -> Data {
        var data = Data()
        let crlf = "\r\n"
        let mime = "audio/mp4"

        if let clientTranscriptionId, !clientTranscriptionId.isEmpty {
            data.append(Data("--\(boundary)\(crlf)".utf8))
            data.append(Data(("Content-Disposition: "
                + "form-data; name=\"client_transcription_id\"\(crlf)\(crlf)")
                    .utf8))
            data.append(Data("\(clientTranscriptionId)\(crlf)".utf8))
        }

        data.append(Data("--\(boundary)\(crlf)".utf8))
        data.append(
            Data(("Content-Disposition: "
                + "form-data; name=\"audio\"; "
                    + "filename=\"\(filename)\"\(crlf)").utf8)
        )
        data.append(Data("Content-Type: \(mime)\(crlf)\(crlf)".utf8))
        data.append(fileData)
        data.append(Data(crlf.utf8))
        data.append(Data("--\(boundary)--\(crlf)".utf8))
        return data
    }

    private struct VoiceQueryFields {
        let sessionId: String
        let useKnowledgeBase: Bool
        let transcriptionHint: String
    }

    private static func multipartVoiceQueryBody(
        boundary: String,
        fields: VoiceQueryFields,
        fileData: Data,
        filename: String
    ) -> Data {
        var data = Data()
        let crlf = "\r\n"
        let mime = "audio/mp4"

        data.append(Data("--\(boundary)\(crlf)".utf8))
        data.append(Data(("Content-Disposition: form-data; "
            + "name=\"session_id\"\(crlf)\(crlf)").utf8))
        data.append(Data("\(fields.sessionId)\(crlf)".utf8))

        data.append(Data("--\(boundary)\(crlf)".utf8))
        data.append(Data(("Content-Disposition: "
            + "form-data; name=\"use_knowledge_base\"\(crlf)\(crlf)").utf8))
        data.append(Data("\(fields.useKnowledgeBase)\(crlf)".utf8))

        data.append(Data("--\(boundary)\(crlf)".utf8))
        data.append(Data(("Content-Disposition: "
            + "form-data; name=\"transcription_hint\"\(crlf)\(crlf)").utf8))
        data.append(Data("\(fields.transcriptionHint)\(crlf)".utf8))

        data.append(Data("--\(boundary)\(crlf)".utf8))
        data.append(
            Data(("Content-Disposition: "
                + "form-data; name=\"audio\"; "
                    + "filename=\"\(filename)\"\(crlf)").utf8)
        )
        data.append(Data("Content-Type: \(mime)\(crlf)\(crlf)".utf8))
        data.append(fileData)
        data.append(Data(crlf.utf8))
        data.append(Data("--\(boundary)--\(crlf)".utf8))
        return data
    }

    private static func multipartAttachmentBody(
        boundary: String,
        fileData: Data,
        filename: String,
        mimeType: String,
        useKnowledgeBase: Bool
    ) -> Data {
        var data = Data()
        let crlf = "\r\n"
        data.append(Data("--\(boundary)\(crlf)".utf8))
        data.append(Data(("Content-Disposition: "
            + "form-data; name=\"use_knowledge_base\"\(crlf)\(crlf)").utf8))
        data.append(Data("\(useKnowledgeBase)\(crlf)".utf8))
        data.append(Data("--\(boundary)\(crlf)".utf8))
        data.append(
            Data(("Content-Disposition: "
                + "form-data; name=\"file\"; "
                    + "filename=\"\(filename)\"\(crlf)").utf8)
        )
        data.append(Data("Content-Type: \(mimeType)\(crlf)\(crlf)".utf8))
        data.append(fileData)
        data.append(Data(crlf.utf8))
        data.append(Data("--\(boundary)--\(crlf)".utf8))
        return data
    }

    func sendUIEvent(
        sessionId: String,
        actionId: String,
        componentId: String,
        clientSchemaVersion: Int,
        values: [String: StructuredUIFormValue]? = nil
    ) async throws -> KBUIEventResponse {
        let url = baseURL
            .appendingPathComponent("api")
            .appendingPathComponent("sessions")
            .appendingPathComponent(sessionId)
            .appendingPathComponent("ui-events")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        struct Body: Encodable {
            let actionId: String
            let componentId: String
            let clientSchemaVersion: Int
            let values: [String: StructuredUIFormValue]?

            enum CodingKeys: String, CodingKey {
                case actionId = "action_id"
                case componentId = "component_id"
                case clientSchemaVersion = "client_schema_version"
                case values
            }
        }

        request.httpBody = try JSONEncoder().encode(
            Body(
                actionId: actionId,
                componentId: componentId,
                clientSchemaVersion: clientSchemaVersion,
                values: values
            )
        )

        let data = try await performData(request)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let response = try? decoder
            .decode(KBUIEventResponse.self, from: data) else {
            throw KnowledgeBaseAPIError.decodingFailed
        }
        return response
    }
}
