import Foundation

/// Shared demo state for stub clients (no backend). Tests can instantiate a fresh store per case.
final class InMemoryKBStore: @unchecked Sendable {
    private let lock = NSLock()
    private var _sessions: [KBSession]
    private var _archived: [KBSession] = []
    private var _messages: [String: [KBMessage]]

    init(demoSession: Bool = true) {
        if demoSession {
            _sessions = [
                KBSession(
                    id: "demo-session",
                    title: "Demo session",
                    messageCount: 0,
                    updatedAt: Date()
                )
            ]
            _messages = ["demo-session": Self.richDemoMessages()]
        } else {
            _sessions = []
            _messages = [:]
        }
    }

    func sessionsSnapshot() -> [KBSession] {
        lock.lock()
        defer { lock.unlock() }
        return _sessions.map { session in
            let count = _messages[session.id]?.count ?? 0
            return KBSession(
                id: session.id,
                title: session.title,
                messageCount: count,
                updatedAt: session.updatedAt,
                useKnowledgeBase: session.useKnowledgeBase
            )
        }
    }

    func archivedSessionsSnapshot() -> [KBSession] {
        lock.lock()
        defer { lock.unlock() }
        return _archived
    }

    func messages(for sessionId: String) -> [KBMessage] {
        lock.lock()
        defer { lock.unlock() }
        return _messages[sessionId] ?? []
    }

    func replaceMessages(_ messages: [KBMessage], sessionId: String) {
        lock.lock()
        defer { lock.unlock() }
        _messages[sessionId] = messages
    }

    func deleteSession(id: String) {
        lock.lock()
        defer { lock.unlock() }
        _sessions.removeAll { $0.id == id }
        _archived.removeAll { $0.id == id }
        _messages.removeValue(forKey: id)
    }

    @discardableResult
    func archiveSession(id: String) -> KBSession {
        lock.lock()
        defer { lock.unlock() }
        guard let index = _sessions.firstIndex(where: { $0.id == id }) else {
            return KBSession(
                id: id,
                title: "Missing",
                messageCount: 0,
                updatedAt: Date()
            )
        }
        let session = _sessions.remove(at: index)
        _archived.insert(session, at: 0)
        return session
    }

    @discardableResult
    func restoreSession(id: String) -> KBSession {
        lock.lock()
        defer { lock.unlock() }
        guard let index = _archived.firstIndex(where: { $0.id == id }) else {
            return KBSession(
                id: id,
                title: "Missing",
                messageCount: 0,
                updatedAt: Date()
            )
        }
        let session = _archived.remove(at: index)
        _sessions.insert(session, at: 0)
        return session
    }

    func updateSessionTitle(id: String, title: String) {
        lock.lock()
        defer { lock.unlock() }
        guard let index = _sessions
            .firstIndex(where: { $0.id == id }) else { return }
        let old = _sessions[index]
        _sessions[index] = KBSession(
            id: old.id,
            title: title,
            messageCount: _messages[id]?.count ?? old.messageCount,
            updatedAt: Date(),
            useKnowledgeBase: old.useKnowledgeBase
        )
    }

    /// Appends a new session (stub / offline).
    @discardableResult
    func createSession(title: String, useKnowledgeBase: Bool = true)
        -> KBSession {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = trimmed.isEmpty ? "New session" : trimmed
        lock.lock()
        defer { lock.unlock() }
        let id = "local-\(UUID().uuidString)"
        let session = KBSession(
            id: id,
            title: name,
            messageCount: 0,
            updatedAt: Date(),
            useKnowledgeBase: useKnowledgeBase
        )
        _sessions.insert(session, at: 0)
        return session
    }

    private static func richDemoMessages() -> [KBMessage] {
        [
            KBMessage(
                id: "demo-photo",
                role: .user,
                content: "Photo from the meeting",
                createdAt: Date().addingTimeInterval(-300),
                attachments: [
                    KBAttachment(
                        id: "att-photo-1",
                        fileType: "photo",
                        fileName: "whiteboard.jpg",
                        fileSize: 2_048,
                        mimeType: "image/jpeg",
                        downloadURL: "demo-photo",
                        transcription: nil
                    )
                ],
                contentFormat: .plain
            ),
            KBMessage(
                id: "demo-voice",
                role: .user,
                content: "🎤 Voice",
                createdAt: Date().addingTimeInterval(-240),
                attachments: [
                    KBAttachment(
                        id: "att-voice-1",
                        fileType: "voice",
                        fileName: "voice.m4a",
                        fileSize: 4_096,
                        mimeType: "audio/mp4",
                        downloadURL: "demo-voice",
                        transcription: "Add a meeting tomorrow at 10"
                    )
                ],
                contentFormat: .plain,
                transcription: "Add a meeting tomorrow at 10"
            ),
            KBMessage(
                id: "demo-md",
                role: .assistant,
                content: "**Summary**\n\n- "
                    + "First point\n- Second point\n\nSee "
                        + "`docs/plan.md` for details.",
                createdAt: Date().addingTimeInterval(-120),
                contentFormat: .markdown
            ),
            KBMessage(
                id: "demo-html",
                role: .assistant,
                content: "<b>HTML reply</b> "
                    + "with <i>emphasis</i> and a <a href=\"https://example.com\">link</a>.",
                createdAt: Date(),
                contentFormat: .html
            )
        ]
    }
}
