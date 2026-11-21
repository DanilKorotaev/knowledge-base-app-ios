@testable import KnowledgeBaseApp
import XCTest

final class KBMessageTests: XCTestCase {
    func testDecodeExternalMessageJSON() throws {
        let json = """
        {
          "id": "e1",
          "role": "external",
          "content": "CI failed",
          "created_at": "2026-11-06T12:00:00Z",
          "external": {
            "summary": "CI failed",
            "detail": "1 test",
            "participant": {"key": "ci", "label": "CI",
            "avatar_url": "/api/ingress/avatars/abc"},
            "links": [{"title": "Run", "url": "https://example.com"}]
          }
        }
        """
        let data = Data(json.utf8)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let message = try decoder.decode(KBMessage.self, from: data)
        XCTAssertEqual(message.role, .external)
        XCTAssertEqual(message.externalSummary, "CI failed")
        XCTAssertEqual(message.external?.detail, "1 test")
        XCTAssertEqual(message.external?.participant?.label, "CI")
        XCTAssertEqual(
            message.external?.participant?.avatarURL,
            "/api/ingress/avatars/abc"
        )
        XCTAssertEqual(
            MessageCopyContent.text(for: message)?.contains("https://example.com"),
            true
        )
    }

    func testDecodeMessageJSON() throws {
        let json = Data("""
        {"id":"m1", "role":"user", "content":"Hello",
        "created_at":"2026-04-04T12:00:00Z"}
        """.utf8)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let message = try decoder.decode(KBMessage.self, from: json)

        XCTAssertEqual(message.id, "m1")
        XCTAssertEqual(message.role, .user)
        XCTAssertEqual(message.content, "Hello")
        XCTAssertNotNil(message.createdAt)
        XCTAssertNil(message.attachments)
    }

    func testDecodeRichMessageJSON() throws {
        let json = Data("""
        {
          "id": "42",
          "role": "assistant",
          "content": "**Bold**",
          "content_format": "markdown",
          "created_at": "2026-06-01T12:00:00Z",
          "attachments": [
            {
              "id": "7",
              "file_type": "voice",
              "file_name": "voice.m4a",
              "mime_type": "audio/mp4",
              "download_url": "/api/sessions/1/attachments/7/file",
              "transcription": "Hello"
            }
          ],
          "transcription": "Hello"
        }
        """.utf8)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let message = try decoder.decode(KBMessage.self, from: json)

        XCTAssertEqual(message.contentFormat, .markdown)
        XCTAssertEqual(message.attachments?.count, 1)
        XCTAssertEqual(
            message.attachments?.first?.downloadURL,
            "/api/sessions/1/attachments/7/file"
        )
        XCTAssertEqual(message.effectiveTranscription, "Hello")
    }

    func testVoiceOnlyDetection() {
        let voiceOnly = KBMessage(
            id: "v",
            role: .user,
            content: "🎤 Voice",
            createdAt: nil,
            attachments: [
                KBAttachment(
                    id: "1",
                    fileType: "voice",
                    fileName: nil,
                    fileSize: nil,
                    mimeType: "audio/mp4",
                    downloadURL: "/x",
                    transcription: "text"
                )
            ]
        )
        XCTAssertTrue(voiceOnly.isVoiceOnly)
    }

    func testContentDuplicateTranscriptionHidesSecondBlock() {
        let tr = "Прошел я ТО, поменял масло. Пробег 39 586."
        let message = KBMessage(
            id: "v2",
            role: .user,
            content: tr,
            createdAt: nil,
            attachments: [
                KBAttachment(
                    id: "1",
                    fileType: "voice",
                    fileName: "voice.ogg",
                    fileSize: 100,
                    mimeType: "audio/ogg",
                    downloadURL: "/x",
                    transcription: tr
                )
            ],
            transcription: tr
        )
        XCTAssertTrue(message.contentDuplicatesVoiceTranscription)
        XCTAssertTrue(message.isVoiceOnly)
        XCTAssertNil(message.bubbleTextContent)
    }

    func testCompositePhotoVoiceShowsTranscriptionOnce() {
        let tr = "Текст расшифровки голосового сообщения."
        let message = KBMessage(
            id: "cv",
            role: .user,
            content: tr,
            createdAt: nil,
            attachments: [
                KBAttachment(
                    id: "p",
                    fileType: "photo",
                    fileName: "a.jpg",
                    fileSize: 100,
                    mimeType: "image/jpeg",
                    downloadURL: "/p",
                    transcription: nil
                ),
                KBAttachment(
                    id: "v",
                    fileType: "voice",
                    fileName: "v.m4a",
                    fileSize: 100,
                    mimeType: "audio/mp4",
                    downloadURL: "/v",
                    transcription: tr
                )
            ],
            transcription: tr
        )
        XCTAssertTrue(message.isCompositeAttachmentMessage)
        XCTAssertFalse(message.isSingleVoiceOnlyMessage)
        XCTAssertNil(message.bubbleTextContent)
    }

    func testCompositePhotoVoiceKeepsExtraText() {
        let tr = "Голосовая часть."
        let message = KBMessage(
            id: "cv2",
            role: .user,
            content: "\(tr)\n\nПодпись к фото.",
            createdAt: nil,
            attachments: [
                KBAttachment(
                    id: "p",
                    fileType: "photo",
                    fileName: "a.jpg",
                    fileSize: 100,
                    mimeType: "image/jpeg",
                    downloadURL: "/p",
                    transcription: nil
                ),
                KBAttachment(
                    id: "v",
                    fileType: "voice",
                    fileName: "v.m4a",
                    fileSize: 100,
                    mimeType: "audio/mp4",
                    downloadURL: "/v",
                    transcription: tr
                )
            ]
        )
        XCTAssertEqual(message.bubbleTextContent, "Подпись к фото.")
    }
}

extension KBMessageTests {
    func testPlainTextPreservesNewlines() {
        let message = KBMessage(
            id: "plain",
            role: .user,
            content: "Line one\nLine two",
            createdAt: nil,
            contentFormat: .plain
        )
        XCTAssertEqual(message.bubbleTextContent, "Line one\nLine two")
    }

    func testComposedVoiceTranscription_joinsMultipleVoices() {
        let message = KBMessage(
            id: "mv",
            role: .user,
            content: "Two clips",
            createdAt: nil,
            attachments: [
                KBAttachment(
                    id: "v1",
                    fileType: "voice",
                    fileName: "a.m4a",
                    fileSize: 10,
                    mimeType: "audio/mp4",
                    downloadURL: "/a",
                    transcription: "First"
                ),
                KBAttachment(
                    id: "v2",
                    fileType: "voice",
                    fileName: "b.m4a",
                    fileSize: 10,
                    mimeType: "audio/mp4",
                    downloadURL: "/b",
                    transcription: "Second"
                )
            ]
        )

        XCTAssertEqual(message.composedVoiceTranscription, "First\n\nSecond")
        XCTAssertTrue(message.isCompositeAttachmentMessage)
    }

    func testContentDuplicateTranscription_prefixOverlap() {
        let longer = String(repeating: "x", count: 100)
        let shorter = String(repeating: "x", count: 86)
        let message = KBMessage(
            id: "prefix",
            role: .user,
            content: shorter,
            createdAt: nil,
            attachments: [
                KBAttachment(
                    id: "v",
                    fileType: "voice",
                    fileName: "v.m4a",
                    fileSize: 1,
                    mimeType: "audio/mp4",
                    downloadURL: "/v",
                    transcription: longer
                )
            ],
            transcription: longer
        )

        XCTAssertTrue(message.contentDuplicatesVoiceTranscription)
    }

    func testVoiceOnly_voiceNoteMarker() {
        let message = KBMessage(
            id: "vn",
            role: .user,
            content: "voice note",
            createdAt: nil,
            attachments: [
                KBAttachment(
                    id: "v",
                    fileType: "voice",
                    fileName: "v.m4a",
                    fileSize: 1,
                    mimeType: "audio/mp4",
                    downloadURL: "/v",
                    transcription: "spoken"
                )
            ]
        )

        XCTAssertTrue(message.isVoiceOnly)
    }

    func testResolvedContentFormat_defaultsByRole() {
        let assistant = KBMessage(
            id: "a",
            role: .assistant,
            content: "hi",
            createdAt: nil
        )
        let user
            = KBMessage(id: "u", role: .user, content: "hi", createdAt: nil)

        XCTAssertEqual(assistant.resolvedContentFormat, .markdown)
        XCTAssertEqual(user.resolvedContentFormat, .plain)
    }

    func testPipelineErrorMessageClassifier() {
        let error = KBMessage(
            id: "e",
            role: .assistant,
            content: "❌ Произошла ошибка. Попробуйте "
                + "позже или обратитесь к администратору.",
            createdAt: nil
        )
        let recorded = "Готово, "
            + "всё записано."
        let ok = KBMessage(
            id: "ok",
            role: .assistant,
            content: recorded,
            createdAt: nil
        )
        let user = KBMessage(
            id: "u",
            role: .user,
            content: "❌ " + "Произошла ошибка",
            createdAt: nil
        )

        XCTAssertTrue(error.isPipelineErrorMessage)
        XCTAssertFalse(ok.isPipelineErrorMessage)
        XCTAssertFalse(user.isPipelineErrorMessage)
        XCTAssertTrue(
            PipelineErrorMessageClassifier.isPipelineErrorMessage("An "
            + "error occurred. Try again later."))
    }

    func testMessageCopyContent_usesFullMarkdownSource() {
        let markdown = """
        ## Title
        **bold**

        - one
        - two
        """
        let message = KBMessage(
            id: "a",
            role: .assistant,
            content: markdown,
            createdAt: nil
        )
        XCTAssertEqual(MessageCopyContent.text(for: message), markdown)
    }

    func testMessageCopyContent_fallsBackToVoiceTranscription() {
        let message = KBMessage(
            id: "v",
            role: .user,
            content: "🎤",
            createdAt: nil,
            attachments: [
                KBAttachment(
                    id: "a1",
                    fileType: "voice",
                    fileName: "v.m4a",
                    fileSize: 1,
                    mimeType: "audio/mp4",
                    downloadURL: "/v",
                    transcription: "hello from voice"
                )
            ]
        )
        XCTAssertEqual(MessageCopyContent.text(for: message), "hello "
            + "from voice")
    }

    func testImageAndVoiceAttachmentFilters() {
        let message = KBMessage(
            id: "mix",
            role: .user,
            content: "caption",
            createdAt: nil,
            attachments: [
                KBAttachment(
                    id: "p",
                    fileType: "photo",
                    fileName: "p.jpg",
                    fileSize: 1,
                    mimeType: "image/jpeg",
                    downloadURL: "/p",
                    transcription: nil
                ),
                KBAttachment(
                    id: "v",
                    fileType: "voice",
                    fileName: "v.m4a",
                    fileSize: 1,
                    mimeType: "audio/mp4",
                    downloadURL: "/v",
                    transcription: "voice text"
                )
            ]
        )

        XCTAssertEqual(message.imageAttachments.count, 1)
        XCTAssertEqual(message.voiceAttachments.count, 1)
        XCTAssertEqual(message.effectiveTranscription, "voice text")
    }
}
