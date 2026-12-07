import SwiftUI

/// Hold-to-record overlay matching Figma `Screen / Chat — Recording` / Locked.
/// Gestures stay on `ChatMicButton` in the composer (kept mounted, hidden).
struct MicRecordControl: View {
    @Bindable var viewModel: VoiceRecordingViewModel
    /// When true, drop outer padding / nested surface (composer already has chrome).
    var embedsInComposer: Bool = false

    var body: some View {
        Group {
            if viewModel.phase == .locked {
                lockedBar
            } else if viewModel.phase == .holding {
                holdingChrome
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, embedsInComposer ? 0 : 12)
        .padding(.top, embedsInComposer ? 0 : 8)
        .padding(.bottom, embedsInComposer ? 0 : 10)
    }

    private var holdingChrome: some View {
        VStack(alignment: .trailing, spacing: 8) {
            lockCapsule
            holdingBar
        }
    }

    private var lockCapsule: some View {
        VStack(spacing: 4) {
            Image(systemName: "lock.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Palette.Text.contrast.color)
            Image(systemName: "chevron.up")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Palette.Text.secondary.color)
        }
        .frame(width: 36, height: 51)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Palette.Background.surface.color)
        )
        .padding(.trailing, 4)
        .accessibilityHidden(true)
    }

    private var holdingBar: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(Palette.UI.danger.color)
                .frame(width: 8, height: 8)
                .accessibilityHidden(true)

            TimelineView(.periodic(from: .now, by: 0.2)) { context in
                Text(durationLabel(at: context.date))
                    .font(.system(size: 15, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(Palette.Text.primary.color)
            }

            Image(systemName: "chevron.left")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Palette.Text.secondary.color)

            Text("voice.slide_to_cancel")
                .font(.system(size: 15, weight: .regular))
                .foregroundStyle(Palette.Text.secondary.color)
                .lineLimit(1)
                .minimumScaleFactor(0.85)

            Spacer(minLength: 8)

            // Visual twin of the live `ChatMicButton` under the transparent composer.
            Circle()
                .fill(Palette.UI.danger.color)
                .frame(width: 36, height: 36)
                .overlay {
                    Image(systemName: "mic.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Palette.Text.contrast.color)
                }
                .accessibilityHidden(true)
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .frame(height: 52)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(Palette.Background.surface.color)
        )
    }

    private var lockedBar: some View {
        HStack(spacing: 8) {
            Button {
                viewModel.cancelLockedSession()
            } label: {
                Image(systemName: "trash.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Palette.UI.danger.color)
                    .frame(width: 36, height: 36)
                    .background(
                        Circle().fill(Palette.Background.elevated.color)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("voice.delete"))

            TimelineView(.periodic(from: .now, by: 0.05)) { _ in
                RecordingWaveformView(
                    level: viewModel.currentMeterLevelForDisplay()
                )
            }
            .frame(width: 105, height: 22)
            .opacity(viewModel.isLockedRecordingPaused ? 0.35 : 1)

            Spacer(minLength: 4)

            TimelineView(.periodic(from: .now, by: 0.2)) { context in
                Text(durationLabel(at: context.date))
                    .font(.system(size: 15, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(Palette.Text.primary.color)
            }

            if viewModel.isLockedRecordingPaused {
                Button {
                    viewModel.resumeLockedSession()
                } label: {
                    Image(systemName: "play.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Palette.Text.contrast.color)
                        .frame(width: 36, height: 36)
                        .background(
                            Circle().fill(Palette.Background.elevated.color)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("voice.resume"))
            } else {
                Button {
                    viewModel.pauseLockedSession()
                } label: {
                    Image(systemName: "pause.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Palette.Text.contrast.color)
                        .frame(width: 36, height: 36)
                        .background(
                            Circle().fill(Palette.Background.elevated.color)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("voice.pause"))
            }

            Button {
                viewModel.sendLockedSession()
            } label: {
                Image(systemName: "paperplane.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Palette.Background.page.color)
                    .frame(width: 32, height: 32)
                    .background(
                        Circle().fill(Palette.Text.contrast.color)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("voice.send"))
        }
        .padding(.horizontal, embedsInComposer ? 0 : 8)
        .frame(height: 56)
        .background {
            if !embedsInComposer {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(Palette.Background.surface.color)
            }
        }
    }

    private func durationLabel(at date: Date) -> String {
        if viewModel.phase == .locked || viewModel.phase == .holding {
            return formatDuration(viewModel.recordingElapsedDuration(at: date))
        }
        guard let start = viewModel.recordingStartTime() else { return "0:00" }
        let sec = max(0, Int(date.timeIntervalSince(start)))
        return formatDuration(TimeInterval(sec))
    }

    private func formatDuration(_ interval: TimeInterval) -> String {
        let sec = max(0, Int(interval.rounded(.down)))
        return String(format: "%d:%02d", sec / 60, sec % 60)
    }
}

private struct RecordingWaveformView: View {
    var level: Float

    var body: some View {
        GeometryReader { geo in
            let bars = 18
            let spacing: CGFloat = 3
            let barWidth = max(
                2,
                (geo.size.width - spacing * CGFloat(bars - 1)) / CGFloat(bars)
            )
            HStack(spacing: spacing) {
                ForEach(0 ..< bars, id: \.self) { index in
                    let phase = Double(index) / Double(bars) * .pi * 2
                    let jitter = sin(phase + Double(level) * 6) * 0.35 + 1
                    let height = max(
                        4,
                        CGFloat(level) * geo.size.height * CGFloat(jitter)
                    )
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(Palette.UI.accent.color)
                        .frame(width: barWidth, height: height)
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

#Preview {
    MicRecordControl(
        viewModel: VoiceRecordingViewModel(
            chatClient: StubChatAPIClient(store: InMemoryKBStore())
        )
    )
    .background(Palette.Background.page.color)
}
