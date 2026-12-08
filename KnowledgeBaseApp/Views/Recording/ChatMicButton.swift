import SwiftUI

/// Tap-to-record mic for the chat composer (ChatGPT-style: tap starts, confirm sends).
struct ChatMicButton: View {
    enum Style {
        case accentCircle
        case composer
    }

    @Bindable var viewModel: VoiceRecordingViewModel
    var style: Style = .accentCircle

    var body: some View {
        Button {
            viewModel.startTapRecording()
        } label: {
            switch style {
            case .accentCircle:
                accentCircleBody
            case .composer:
                composerBody
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("voice.record_a11y"))
        .disabled(
            viewModel.isSendingVoice
                || viewModel.isTranscribing
                || viewModel.phase != .idle
        )
    }

    private var accentCircleBody: some View {
        ZStack {
            Circle()
                .fill(Palette.UI.accent.color.opacity(0.15))
                .frame(width: 36, height: 36)
            Image(systemName: "mic.fill")
                .font(.body)
                .foregroundStyle(Palette.UI.accent.color)
        }
    }

    private var composerBody: some View {
        Image(systemName: "mic")
            .font(.title3)
            .foregroundStyle(Palette.Icon.primary.color)
            .frame(width: 36, height: 36)
            .contentShape(Rectangle())
    }
}
