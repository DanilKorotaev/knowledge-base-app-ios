import SwiftUI
import UIKit

enum VoiceTranscriptionPhase: Equatable {
    case idle
    case loading
    case ready
    case failed(String)
}

/// Coordinates mic gestures, AV capture, Whisper transcribe, and post-record review before sending text to chat.
@MainActor
@Observable
final class VoiceRecordingViewModel {
    enum Phase: Equatable {
        case idle
        case holding
        case locked
    }

    enum LockedRecordingState: Equatable {
        case recording
        case paused
    }

    private(set) var phase: Phase = .idle
    private(set) var lockedRecordingState: LockedRecordingState?
    private(set) var errorMessage: String?
    private(set) var showPostRecordReview = false
    private(set) var isTranscribing = false
    private(set) var isSendingVoice = false
    private(set) var transcriptionPhase: VoiceTranscriptionPhase = .idle
    private(set) var lastRecordedFileURL: URL?
    var transcriptionDraft: String = ""
    private let recordingService: VoiceRecordingServiceProtocol
    private let chatClient: ChatAPIClientProtocol
    private let idleTimerLock: ScreenIdleTimerLocking
    private var keepsScreenAwake = false

    /// When set, recording finishes into the chat composer draft instead of `PostRecordingReviewSheet`.
    var deferToComposer: Bool = false
    var onComposerRecordingFinished: ((URL) -> Void)?
    /// MainView hook: return `true` when the host handled routing (e.g. navigated to default chat).
    var recordingFinishedOutsideChatHandler: ((URL) -> Bool)?

    private var recordingStartedForGesture = false
    private var cancelledByGesture = false
    private var lockedByGesture = false
    private var recordingStartDate: Date?
    private var didStartTranscriptionForReview = false
    /// Stable id for post-sheet Whisper retries (server-side cache key).
    private var reviewTranscriptionId: String?

    private let impactLight = UIImpactFeedbackGenerator(style: .light)
    private let impactMedium = UIImpactFeedbackGenerator(style: .medium)
    private let notification = UINotificationFeedbackGenerator()

    init(
        recordingService: VoiceRecordingServiceProtocol
            = VoiceRecordingService(),
        chatClient: ChatAPIClientProtocol,
        idleTimerLock: ScreenIdleTimerLocking
            = UIApplicationScreenIdleTimerLock.shared
    ) {
        self.recordingService = recordingService
        self.chatClient = chatClient
        self.idleTimerLock = idleTimerLock
        impactLight.prepare()
        impactMedium.prepare()
    }

    var isRecordingActive: Bool {
        phase != .idle || showPostRecordReview
    }

    var canSendTranscription: Bool {
        !transcriptionDraft.trimmingCharacters(in: .whitespacesAndNewlines)
            .isEmpty
            && !isTranscribing
            && !isSendingVoice
            && transcriptionPhase != .loading
    }

    var transcriptionFailureMessage: String? {
        if case .failed(let message) = transcriptionPhase {
            return message
        }
        return nil
    }

    func recordingStartTime() -> Date? {
        recordingStartDate
    }

    func recordingElapsedDuration(at date: Date = Date()) -> TimeInterval {
        recordingService.elapsedDuration(at: date)
    }

    var isLockedRecordingPaused: Bool {
        lockedRecordingState == .paused
    }

    /// Read-only metering sample for waveform UI (safe to call from `TimelineView` body).
    func currentMeterLevelForDisplay() -> Float {
        recordingService.updateMetering()
        return recordingService.normalizedMeterLevel
    }

    /// ChatGPT-style: tap mic once to start locked recording (no hold).
    func startTapRecording() {
        guard phase == .idle, !isSendingVoice, !isTranscribing else { return }
        errorMessage = nil
        cancelledByGesture = false
        lockedByGesture = true
        recordingStartedForGesture = true
        phase = .locked
        lockedRecordingState = .recording
        recordingStartDate = Date()
        impactLight.impactOccurred()
        dismissKeyboard()
        Task { await startRecordingAsync() }
    }

    func handleDragChanged(_ translation: CGSize) {
        // Legacy hold path kept for tests / older call sites.
        if !recordingStartedForGesture {
            startTapRecording()
        }

        if RecordingGestureLogic.shouldTriggerCancel(
            translation: translation,
            isLocked: lockedByGesture,
            alreadyCancelled: cancelledByGesture
        ) {
            cancelledByGesture = true
            Task { await cancelDueToGesture() }
            return
        }

        if RecordingGestureLogic.shouldTriggerLock(
            translation: translation,
            isLocked: lockedByGesture,
            alreadyCancelled: cancelledByGesture
        ) {
            lockedByGesture = true
            phase = .locked
            lockedRecordingState = .recording
            impactMedium.impactOccurred()
        }
    }

    func handleDragEnded(_ translation: CGSize) {
        if cancelledByGesture {
            resetGestureFlags()
            return
        }

        if lockedByGesture || phase == .locked {
            phase = .locked
            lockedRecordingState = lockedRecordingState ?? .recording
            resetGestureFlagsPreservingLockedPhase()
            return
        }

        resetGestureFlags()
        Task { await finishHoldAndOpenReview() }
    }

    func cancelLockedSession() {
        releaseScreenAwake()
        Task {
            await cancelDueToGesture()
        }
    }

    func clearError() {
        errorMessage = nil
    }

    func sendLockedSession() {
        releaseScreenAwake()
        Task { await finishHoldAndOpenReview() }
    }

    func pauseLockedSession() {
        Task { await pauseLockedSessionAsync() }
    }

    func resumeLockedSession() {
        Task { await resumeLockedSessionAsync() }
    }

    func handleScenePhaseChange(_ scenePhase: ScenePhase) {
        guard phase == .locked else { return }
        let isPaused = lockedRecordingState == .paused
        guard VoiceRecordingSessionLogic.shouldAutoPauseOnBackground(
            isLocked: true,
            isPaused: isPaused
        ) else { return }

        switch scenePhase {
        case .background, .inactive:
            Task { await pauseLockedSessionAsync() }
        case .active:
            break
        @unknown default:
            break
        }
    }

    /// Called when the post-record sheet appears — uploads audio for Whisper only.
    func transcribeRecordedAudioIfNeeded() async {
        guard let url = lastRecordedFileURL else { return }
        guard !didStartTranscriptionForReview else { return }
        didStartTranscriptionForReview = true
        let clientId = reviewTranscriptionId ?? UUID().uuidString
        reviewTranscriptionId = clientId
        isTranscribing = true
        transcriptionPhase = .loading
        errorMessage = nil
        defer { isTranscribing = false }
        do {
            transcriptionDraft = try await VoiceTranscriptionRetry.transcribe(
                client: chatClient,
                audioURL: url,
                clientTranscriptionId: clientId
            )
            transcriptionPhase = .ready
        } catch {
            transcriptionPhase =
                .failed(VoicePipelineErrorMessage.forTranscription(error))
        }
    }

    func retryTranscription() async {
        didStartTranscriptionForReview = false
        transcriptionPhase = .idle
        await transcribeRecordedAudioIfNeeded()
    }

    /// Sends edited text; keeps the recording as a voice attachment when the audio file is still available.
}

extension VoiceRecordingViewModel {
    func confirmPostRecordUpload(sessionId: String?, useKnowledgeBase: Bool) {
        Task {
            let trimmed = transcriptionDraft
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            guard let sessionId else {
                errorMessage = "Open a chat or create a session to send."
                return
            }
            isSendingVoice = true
            errorMessage = nil
            defer { isSendingVoice = false }
            do {
                AssistantReplyPhaseNotification
                    .post(sessionId: sessionId, phase: .waiting)
                let audioURL = lastRecordedFileURL
                let stream: AsyncThrowingStream<AssistantStreamEvent, Error>
                if let audioURL {
                    stream = try await chatClient.streamVoiceMessage(
                        sessionId: sessionId,
                        audioFileURL: audioURL,
                        text: trimmed,
                        useKnowledgeBase: useKnowledgeBase
                    )
                } else {
                    stream = try await chatClient.streamTextMessage(
                        sessionId: sessionId,
                        text: trimmed,
                        useKnowledgeBase: useKnowledgeBase
                    )
                }
                try await AssistantReplyStreamConsumer
                    .consume(stream) { update in
                        AssistantReplyPhaseNotification
                            .post(sessionId: sessionId, update: update)
                    }

                if let url = lastRecordedFileURL {
                    PendingVoiceStore.deleteRecording(at: url)
                    lastRecordedFileURL = nil
                }
                transcriptionDraft = ""
                showPostRecordReview = false
                didStartTranscriptionForReview = false
                transcriptionPhase = .idle

                NotificationCenter.default.post(
                    name: .kbSessionThreadDidChange,
                    object: nil,
                    userInfo: [KBNotificationUserInfoKey.sessionId: sessionId]
                )
                notification.notificationOccurred(.success)
            } catch {
                AssistantReplyPhaseNotification
                    .post(sessionId: sessionId, phase: .idle)
                errorMessage = VoicePipelineErrorMessage.forSend(error)
            }
        }
    }

    func dismissPostRecordReview() {
        if let url = lastRecordedFileURL {
            PendingVoiceStore.deleteRecording(at: url)
            try? FileManager.default.removeItem(at: url)
            lastRecordedFileURL = nil
        }
        transcriptionDraft = ""
        showPostRecordReview = false
        didStartTranscriptionForReview = false
        transcriptionPhase = .idle
    }

    // MARK: - Private

    private func startRecordingAsync() async {
        do {
            try await recordingService.startRecording()
            setScreenAwake(true)
        } catch {
            releaseScreenAwake()
            if !cancelledByGesture {
                errorMessage = error.localizedDescription
            }
            phase = .idle
            lockedRecordingState = nil
            recordingStartDate = nil
        }
    }

    private func cancelDueToGesture() async {
        notification.notificationOccurred(.warning)
        await cancelRecordingCleanup()
    }

    private func cancelRecordingCleanup() async {
        try? await recordingService.cancelRecording()
        releaseScreenAwake()
        phase = .idle
        lockedRecordingState = nil
        recordingStartDate = nil
        lastRecordedFileURL = nil
        didStartTranscriptionForReview = false
        resetGestureFlags()
    }

    private func pauseLockedSessionAsync() async {
        guard VoiceRecordingSessionLogic.canManualPause(
            isLocked: phase == .locked,
            isPaused: lockedRecordingState == .paused
        ) else { return }
        do {
            try await recordingService.pauseRecording()
            lockedRecordingState = .paused
            releaseScreenAwake()
            impactLight.impactOccurred()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func resumeLockedSessionAsync() async {
        guard VoiceRecordingSessionLogic.canResume(
            isLocked: phase == .locked,
            isPaused: lockedRecordingState == .paused
        ) else { return }
        do {
            try await recordingService.resumeRecording()
            lockedRecordingState = .recording
            setScreenAwake(true)
            impactLight.impactOccurred()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func finishHoldAndOpenReview() async {
        guard !cancelledByGesture else { return }
        releaseScreenAwake()
        do {
            let url = try await recordingService.stopRecording()
            if let persisted = try? PendingVoiceStore
                .persistRecording(from: url) {
                if persisted != url {
                    try? FileManager.default.removeItem(at: url)
                }
                lastRecordedFileURL = persisted
            } else {
                lastRecordedFileURL = url
            }
            transcriptionDraft = ""
            didStartTranscriptionForReview = false
            transcriptionPhase = .idle
            phase = .idle
            lockedRecordingState = nil
            recordingStartDate = nil
            releaseScreenAwake()
            notification.notificationOccurred(.success)

            let handoffURL = lastRecordedFileURL ?? url

            if deferToComposer {
                onComposerRecordingFinished?(handoffURL)
                return
            }

            if recordingFinishedOutsideChatHandler?(handoffURL) == true {
                return
            }

            showPostRecordReview = true
        } catch {
            errorMessage = error.localizedDescription
            try? await recordingService.cancelRecording()
            releaseScreenAwake()
            phase = .idle
            lockedRecordingState = nil
            recordingStartDate = nil
        }
    }

    private func setScreenAwake(_ awake: Bool) {
        keepsScreenAwake = awake
        idleTimerLock.setIdleTimerDisabled(awake)
    }

    private func releaseScreenAwake() {
        keepsScreenAwake = false
        idleTimerLock.setIdleTimerDisabled(false)
    }

    private func resetGestureFlags() {
        recordingStartedForGesture = false
        cancelledByGesture = false
        lockedByGesture = false
    }

    private func resetGestureFlagsPreservingLockedPhase() {
        recordingStartedForGesture = false
        cancelledByGesture = false
        lockedByGesture = false
    }

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }
}
