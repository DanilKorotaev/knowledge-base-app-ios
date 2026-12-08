import AVFoundation
import SwiftUI

struct VoiceMessageBubble: View {
    let attachment: KBAttachment
    let transcription: String?
    let showsTranscription: Bool
    let collapsedByDefault: Bool
    let loader: KBAttachmentLoaderProtocol?
    var chrome: ChatBubbleChrome = .incoming

    @State private var isExpanded: Bool
    @State private var player: AVAudioPlayer?
    @State private var isPlaying = false
    @State private var progress: Double = 0
    @State private var knownDuration: TimeInterval = 0
    @State private var loadError: String?
    @State private var timer: Timer?
    @State private var didPrefetchDuration = false

    init(
        attachment: KBAttachment,
        transcription: String?,
        showsTranscription: Bool = true,
        collapsedByDefault: Bool,
        loader: KBAttachmentLoaderProtocol?,
        chrome: ChatBubbleChrome = .incoming
    ) {
        self.attachment = attachment
        self.transcription = transcription
        self.showsTranscription = showsTranscription
        self.collapsedByDefault = collapsedByDefault
        self.loader = loader
        self.chrome = chrome
        _isExpanded = State(initialValue: !collapsedByDefault)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Button {
                    Task { await togglePlayback() }
                } label: {
                    Image(
                        systemName: isPlaying ? "pause.circle.fill"
                            : "play.circle.fill"
                    )
                    .font(.system(size: 28))
                    .foregroundStyle(chrome.controlFill)
                    .symbolRenderingMode(.monochrome)
                }
                .buttonStyle(.plain)
                .disabled(loadError != nil)
                .accessibilityLabel(
                    Text(isPlaying ? "voice.pause" : "voice.resume")
                )

                VoicePlaybackWaveform(progress: progress, chrome: chrome)
                    .frame(maxWidth: .infinity)
                    .frame(height: 22)
                    .allowsHitTesting(false)

                Text(durationLabel)
                    .font(.caption.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(chrome.secondaryText)
                    .allowsHitTesting(false)
            }
            .task(id: attachment.id) {
                await prefetchDurationIfNeeded()
            }

            if let loadError {
                Text(loadError)
                    .font(.caption)
                    .foregroundStyle(chrome.secondaryText)
            }

            if showsTranscription, let transcription, !transcription.isEmpty {
                Button {
                    withAnimation(.snappy(duration: 0.25)) {
                        isExpanded.toggle()
                    }
                } label: {
                    HStack(alignment: .top, spacing: 8) {
                        Text(
                            isExpanded
                                ? transcription
                                : transcription.firstLinePreview
                        )
                        .font(.subheadline)
                        .foregroundStyle(
                            isExpanded
                                ? chrome.primaryText
                                : chrome.secondaryText
                        )
                        .multilineTextAlignment(.leading)
                        .lineLimit(isExpanded ? nil : 1)
                        .frame(maxWidth: .infinity, alignment: .leading)

                        Image(
                            systemName: isExpanded
                                ? "chevron.up" : "chevron.down"
                        )
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(chrome.secondaryText)
                        .padding(.top, 2)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(
                    Text(
                        isExpanded
                            ? "common.expanded" : "common.collapsed"
                    )
                )
            }
        }
    }

    private var durationLabel: String {
        let totalSeconds = resolvedDurationSeconds
        guard totalSeconds > 0 else { return "0:00" }
        let total = Int(totalSeconds.rounded(.down))
        let shown: Int
        if isPlaying, let player {
            shown = Int(player.currentTime.rounded(.down))
        } else {
            shown = total
        }
        return String(format: "%d:%02d", shown / 60, shown % 60)
    }

    private var resolvedDurationSeconds: TimeInterval {
        if let player, player.duration > 0 {
            return player.duration
        }
        return knownDuration
    }

    private func togglePlayback() async {
        if isPlaying {
            player?.pause()
            isPlaying = false
            stopTimer()
            return
        }
        if player == nil {
            await preparePlayer(reportErrors: true)
        }
        guard let player else { return }
        player.play()
        isPlaying = true
        startTimer()
    }

    private func prefetchDurationIfNeeded() async {
        guard !didPrefetchDuration else { return }
        didPrefetchDuration = true
        guard player == nil, knownDuration <= 0 else { return }
        if let local = localFileURL(from: attachment.downloadURL),
           let seconds = await assetDurationSeconds(url: local) {
            knownDuration = seconds
            return
        }
        // Remote/cached: prepare once so total length is visible before play.
        await preparePlayer(reportErrors: false)
    }

    private func assetDurationSeconds(url: URL) async -> TimeInterval? {
        let asset = AVURLAsset(url: url)
        do {
            let duration = try await asset.load(.duration)
            let seconds = CMTimeGetSeconds(duration)
            guard seconds.isFinite, seconds > 0 else { return nil }
            return seconds
        } catch {
            return nil
        }
    }

    private func preparePlayer(reportErrors: Bool) async {
        if let local = localFileURL(from: attachment.downloadURL) {
            do {
                let data = try Data(contentsOf: local)
                let next = try AVAudioPlayer(data: data)
                next.prepareToPlay()
                player = next
                if next.duration > 0 {
                    knownDuration = next.duration
                }
                progress = 0
                return
            } catch {
                if reportErrors {
                    loadError = "Could not load audio"
                }
                return
            }
        }

        guard let path = attachment.downloadURL, let loader else {
            if reportErrors {
                loadError = "Voice unavailable"
            }
            return
        }
        do {
            let data = try await loader.fetchData(from: path)
            let next = try AVAudioPlayer(data: data)
            next.prepareToPlay()
            player = next
            if next.duration > 0 {
                knownDuration = next.duration
            }
            progress = 0
        } catch {
            if reportErrors {
                loadError = "Could not load audio"
            }
        }
    }

    private func startTimer() {
        stopTimer()
        timer = Timer
            .scheduledTimer(withTimeInterval: 0.2, repeats: true) { _ in
                guard let player else { return }
                if player.duration > 0 {
                    progress = player.currentTime / player.duration
                }
                if !player.isPlaying {
                    isPlaying = false
                    progress = 0
                    stopTimer()
                }
            }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func localFileURL(from downloadURL: String?) -> URL? {
        guard let downloadURL, downloadURL
            .hasPrefix("file://") else { return nil }
        return URL(string: downloadURL)
    }
}

enum VoicePlaybackWaveformLogic {
    /// At progress 0 no bars are filled (avoids always painting bar 0).
    static func isBarFilled(index: Int, count: Int, progress: Double) -> Bool {
        guard progress > 0, count > 0, index >= 0, index < count else {
            return false
        }
        return Double(index) < progress * Double(count)
    }
}

private struct VoicePlaybackWaveform: View {
    var progress: Double
    var chrome: ChatBubbleChrome

    private let barHeights: [CGFloat] = [
        5, 9, 14, 18, 11, 7, 16, 20, 13, 8, 15, 10, 6, 17
    ]

    static func isBarFilled(index: Int, count: Int, progress: Double) -> Bool {
        VoicePlaybackWaveformLogic.isBarFilled(
            index: index,
            count: count,
            progress: progress
        )
    }

    var body: some View {
        GeometryReader { geo in
            let spacing: CGFloat = 3
            let count = barHeights.count
            let width = max(
                2,
                (geo.size.width - spacing * CGFloat(count - 1)) / CGFloat(count)
            )
            HStack(alignment: .center, spacing: spacing) {
                ForEach(Array(barHeights.enumerated()), id: \.offset) { item in
                    let filled = VoicePlaybackWaveform.isBarFilled(
                        index: item.offset,
                        count: count,
                        progress: progress
                    )
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(
                            filled
                                ? chrome.controlFill
                                : chrome.secondaryText.opacity(0.35)
                        )
                        .frame(width: width, height: item.element)
                }
            }
            .frame(
                width: geo.size.width,
                height: geo.size.height,
                alignment: .center
            )
        }
    }
}

private extension String {
    var firstLinePreview: String {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        if let end = trimmed.firstIndex(of: "\n") {
            return String(trimmed[..<end])
        }
        return trimmed
    }
}
