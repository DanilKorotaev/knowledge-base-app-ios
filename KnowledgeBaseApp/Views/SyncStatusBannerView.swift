import SwiftUI

/// Compact sync status for the sessions list (Figma Chats notices).
struct SyncStatusBannerView: View {
    let status: SyncStatus

    var body: some View {
        Group {
            if status.isProminent {
                noticeCard
            } else {
                quietLine
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(status.displayText)
    }

    private var quietLine: some View {
        Text(status.displayText)
            .font(.caption)
            .foregroundStyle(Palette.Text.secondary.color)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.vertical, 4)
    }

    private var noticeCard: some View {
        HStack(alignment: .center, spacing: 12) {
            leadingGlyph
            texts
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.Background.surface.color)
        .clipShape(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
        .padding(.horizontal, 16)
    }

    @ViewBuilder private var leadingGlyph: some View {
        switch status {
        case .refreshing:
            ProgressView()
                .controlSize(.regular)
                .tint(Palette.Text.primary.color)
                .frame(width: 26, height: 26)
        case .offline:
            Image(systemName: "wifi.slash")
                .font(.body)
                .foregroundStyle(Palette.Icon.primary.color)
                .frame(width: 26, height: 26)
        case .failed:
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.body)
                .foregroundStyle(Palette.UI.warning.color)
                .frame(width: 26, height: 26)
        default:
            EmptyView()
        }
    }

    @ViewBuilder private var texts: some View {
        switch status {
        case .offline(let date):
            VStack(alignment: .leading, spacing: 2) {
                Text("sync.offline")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Palette.Text.primary.color)
                if let date {
                    Text(
                        L10n.format(
                            "sync.data_from_format",
                            SyncStatusFormatting.relativeAge(since: date)
                        )
                    )
                    .font(.caption)
                    .foregroundStyle(Palette.Text.secondary.color)
                }
            }
        case .failed(let message, let date):
            VStack(alignment: .leading, spacing: 2) {
                Text(
                    message.isEmpty
                        ? L10n.string("sync.failed_default")
                        : message
                )
                .font(.body.weight(.semibold))
                .foregroundStyle(Palette.Text.primary.color)
                .lineLimit(2)
                if let date {
                    Text(
                        L10n.format(
                            "sync.data_from_format",
                            SyncStatusFormatting.relativeAge(since: date)
                        )
                    )
                    .font(.caption)
                    .foregroundStyle(Palette.Text.secondary.color)
                }
            }
        default:
            Text(status.displayText)
                .font(.body.weight(.semibold))
                .foregroundStyle(Palette.Text.primary.color)
                .lineLimit(2)
        }
    }
}
