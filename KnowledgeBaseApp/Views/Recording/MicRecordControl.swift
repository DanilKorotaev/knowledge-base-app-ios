import SwiftUI

/// Locked recording chrome (tap-to-record). Cancel / pause / confirm live here.
struct MicRecordControl: View {
    @Bindable var viewModel: VoiceRecordingViewModel
    /// When true, drop outer padding / nested surface (composer already has chrome).
    var embedsInComposer: Bool = false

    var body: some View {
        Group {
            if viewModel.phase == .locked || viewModel.phase == .holding {
                lockedBar
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, embedsInComposer ? 0 : 12)
        .padding(.top, embedsInComposer ? 0 : 8)
        .padding(.bottom, embedsInComposer ? 0 : 10)
    }

    private var lockedBar: some View {
        HStack(spacing: 10) {
            Button {
                viewModel.cancelLockedSession()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Palette.Text.primary.color)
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
            .frame(maxWidth: .infinity)
            .frame(height: 22)
            .opacity(viewModel.isLockedRecordingPaused ? 0.35 : 1)

            TimelineView(.periodic(from: .now, by: 0.2)) { context in
                Text(durationLabel(at: context.date))
                    .font(.system(size: 15, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(Palette.Text.primary.color)
            }
            .fixedSize()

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
                Image(systemName: "checkmark")
                    .font(.system(size: 14, weight: .bold))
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
        .frame(height: embedsInComposer ? 36 : 56)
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
            let spacing: CGFloat = 2.5
            let minBarWidth: CGFloat = 2.5
            let bars = max(
                12,
                Int((geo.size.width + spacing) / (minBarWidth + spacing))
            )
            let barWidth = max(
                minBarWidth,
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
