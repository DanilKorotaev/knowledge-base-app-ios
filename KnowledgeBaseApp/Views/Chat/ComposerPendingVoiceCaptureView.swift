import SwiftUI

/// Pending transcription states under the composer (`Screen / Chat — Transcribing`
/// / `Voice failed`). Lives inside the composer chrome, not as a message row.
struct ComposerPendingVoiceCaptureView: View {
    let capture: PendingVoiceCapture
    var onRetry: () -> Void
    var onDiscard: () -> Void

    var body: some View {
        Group {
            switch capture.state {
            case .transcribing:
                transcribingRow
            case .failed:
                failedCard
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var transcribingRow: some View {
        HStack(spacing: 10) {
            Image(systemName: "waveform")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Palette.Icon.accent.color)

            Text("voice.transcribing")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Palette.Text.primary.color)

            Spacer(minLength: 8)

            ProgressView()
                .controlSize(.small)
                .tint(Palette.Text.primary.color)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Palette.Background.elevated.color)
        )
    }

    private var failedCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                Image(systemName: "exclamationmark.square.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Palette.UI.warning.color)

                Text("voice.not_recognized")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Palette.Text.primary.color)
                    .lineLimit(2)
                    .minimumScaleFactor(0.9)
            }

            HStack(spacing: 16) {
                Button("voice.retry", action: onRetry)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Palette.Text.link.color)
                    .buttonStyle(.plain)

                Button("voice.delete", action: onDiscard)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Palette.UI.danger.color)
                    .buttonStyle(.plain)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Palette.Background.elevated.color)
        )
    }
}
