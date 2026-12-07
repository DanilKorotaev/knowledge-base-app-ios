import SwiftUI

/// Compact sync status for the sessions list and chat (Figma Chats / Chat notices).
struct SyncStatusBannerView: View {
    let status: SyncStatus

    private let cardRadius: CGFloat = 16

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
            .font(.footnote)
            .foregroundStyle(Palette.Text.secondary.color)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 2)
    }

    private var noticeCard: some View {
        HStack(alignment: .center, spacing: 12) {
            leadingGlyph
            texts
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
        .background(Palette.Background.surface.color)
        .clipShape(
            RoundedRectangle(cornerRadius: cardRadius, style: .continuous)
        )
    }

    @ViewBuilder private var leadingGlyph: some View {
        switch status {
        case .refreshing:
            ProgressView()
                .progressViewStyle(.circular)
                .controlSize(.regular)
                .tint(Palette.Text.primary.color)
                .frame(width: 24, height: 24)
        case .offline:
            Image(systemName: "wifi.slash")
                .font(.body)
                .foregroundStyle(Palette.Text.secondary.color)
                .frame(width: 24, height: 24)
        case .failed:
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.body)
                .foregroundStyle(Palette.UI.warning.color)
                .frame(width: 24, height: 24)
        default:
            EmptyView()
        }
    }

    @ViewBuilder private var texts: some View {
        switch status {
        case .refreshing:
            Text("sync.updating")
                .font(.body.weight(.semibold))
                .foregroundStyle(Palette.Text.primary.color)
                .lineLimit(1)
        case let .offline(date):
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
        case let .failed(message, date):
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
