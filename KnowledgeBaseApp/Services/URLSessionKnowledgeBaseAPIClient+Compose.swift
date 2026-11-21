import Foundation

extension URLSessionKnowledgeBaseAPIClient {
    static func multipartComposeBody(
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

        let transcriptions = draft.voiceClips.map(\.transcriptionSegment)
        if !transcriptions.isEmpty {
            let json = try JSONSerialization
                .data(withJSONObject: transcriptions)
            guard let transcriptionsJSON
                = String(bytes: json, encoding: .utf8) else {
                throw URLError(.cannotDecodeContentData)
            }
            appendField(name: "audio_transcriptions", value: transcriptionsJSON)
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

        for clip in draft.voiceClips {
            let fileData = try Data(contentsOf: clip.audioURL)
            let filename = clip.audioURL.lastPathComponent
            data.append(Data("--\(boundary)\(crlf)".utf8))
            data.append(
                Data(("Content-Disposition: "
                    + "form-data; name=\"audio\"; "
                        + "filename=\"\(filename)\"\(crlf)").utf8)
            )
            data.append(Data("Content-Type: audio/mp4\(crlf)\(crlf)".utf8))
            data.append(fileData)
            data.append(Data(crlf.utf8))
        }

        data.append(Data("--\(boundary)--\(crlf)".utf8))
        return data
    }
}
