import AVFoundation
import Foundation
import WatchKit

#if canImport(WatchConnectivity)
import WatchConnectivity
#endif

enum WatchVoicePhase: Equatable {
    case idle
    case recording
    case sending
}

@MainActor
@Observable
final class WatchVoiceViewModel {
    private(set) var phase: WatchVoicePhase = .idle
    private(set) var recordingStartDate: Date?
    private(set) var pendingRecordings: [WatchPendingRecording] = []
    private(set) var statusMessage: String?
    private(set) var voiceContext: WatchVoiceContext
    private(set) var isPhoneReachable: Bool

    private let recordingService = WatchRecordingService()
    private let connectivity = WatchConnectivityCoordinator.shared
    private let pendingStore = WatchPendingRecordingStore.shared

    init() {
        voiceContext = connectivity.voiceContext
        isPhoneReachable = connectivity.isPhoneReachable
        connectivity.onVoiceContextDidChange = { [weak self] context in
            self?.applyVoiceContext(context)
        }
        connectivity.onReachabilityDidChange = { [weak self] reachable in
            self?.isPhoneReachable = reachable
        }
    }

    var pendingCount: Int {
        pendingRecordings.count
    }

    func onAppear() {
        connectivity.activateIfNeeded()
        applyVoiceContext(connectivity.voiceContext)
        isPhoneReachable = connectivity.isPhoneReachable
        reloadPending()
    }

    func onReachabilityChanged() {
        guard connectivity.isPhoneReachable else { return }
        let pending = pendingStore.loadAll()
        guard !pending.isEmpty else { return }
        connectivity.flushPendingRecordings(pending)
    }

    func reloadPending() {
        pendingRecordings = pendingStore.loadAll()
    }

    func startRecording() {
        guard phase == .idle else { return }
        statusMessage = nil
        phase = .recording
        recordingStartDate = Date()
        Task {
            do {
                try await recordingService.startRecording()
            } catch {
                phase = .idle
                recordingStartDate = nil
                statusMessage = error.localizedDescription
                WKInterfaceDevice.current().play(.failure)
            }
        }
    }

    func cancelRecording() {
        recordingService.cancelRecording()
        phase = .idle
        recordingStartDate = nil
        WKInterfaceDevice.current().play(.click)
    }

    func finishRecording() {
        guard phase == .recording else { return }
        phase = .sending
        Task {
            do {
                let url = try await recordingService.stopRecording()
                let recordingID = UUID().uuidString
                let sessionID = voiceContext.sessionID

                #if canImport(WatchConnectivity)
                connectivity.sendVoiceRecording(
                    fileURL: url,
                    recordingID: recordingID,
                    sessionID: sessionID
                )
                // File deleted in WatchConnectivityCoordinator after transferFile completes.
                if connectivity.isPhoneReachable {
                    statusMessage = "Queued — iPhone will process shortly"
                } else {
                    statusMessage = "Queued — open iPhone app if stuck"
                }
                WKInterfaceDevice.current().play(.success)
                #else
                _ = try pendingStore
                    .saveRecording(from: url, sessionID: sessionID)
                try? FileManager.default.removeItem(at: url)
                reloadPending()
                statusMessage = "Saved locally"
                #endif
            } catch {
                statusMessage = error.localizedDescription
                WKInterfaceDevice.current().play(.failure)
            }
            phase = .idle
            recordingStartDate = nil
        }
    }

    func meterLevelForDisplay() -> Float {
        recordingService.normalizedMeterLevel
    }

    func speakLastResponse() {
        guard let text = voiceContext.lastResponsePreview,
            !text.isEmpty else { return }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "ru-RU")
        AVSpeechSynthesizer().speak(utterance)
    }

    func syncRelayStatusMessage() {
        switch voiceContext.relayStatus {
        case .processing:
            statusMessage = "iPhone is processing…"
        case .success:
            statusMessage = "Reply ready — tap Speak"
        case .error:
            statusMessage = voiceContext.lastResponseError
        case .none:
            break
        }
    }

    private func applyVoiceContext(_ context: WatchVoiceContext) {
        let previousStatus = voiceContext.relayStatus
        voiceContext = context
        syncRelayStatusMessage()
        if context.relayStatus == .success, previousStatus != .success {
            WKInterfaceDevice.current().play(.success)
        }
    }
}
