import SwiftUI

struct BoardListCellView: View {
    let board: KBBoard
    var showsChevron: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(BoardListPresentation.title(for: board))
                    .font(.headline)
                    .foregroundStyle(Palette.Text.primary.color)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if showsChevron {
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Palette.Text.hint.color)
                        .accessibilityHidden(true)
                }
            }

            if let subtitle = BoardListPresentation.subtitle(for: board) {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(Palette.Text.secondary.color)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if let metrics = board.listCell?.metrics, !metrics.isEmpty {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(
                        Array(metrics.prefix(3).enumerated()),
                        id: \.offset
                    ) { _, metric in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(metric.value)
                                .font(
                                    .subheadline.weight(.semibold)
                                        .monospacedDigit()
                                )
                                .foregroundStyle(Palette.Text.primary.color)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            Text(metric.label)
                                .font(.caption2)
                                .foregroundStyle(Palette.Text.secondary.color)
                                .lineLimit(2)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.top, 2)
            }

            if let status = board.listCell?.statusText, !status.isEmpty {
                Text(status)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(statusColor)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(statusColor.opacity(0.16))
                    .clipShape(Capsule())
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.Background.surface.color)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var statusColor: Color {
        switch BoardListPresentation.statusTone(board.listCell?.statusTone) {
        case .ok:
            return Palette.UI.success.color
        case .warn:
            return Palette.UI.warning.color
        case .error:
            return Palette.UI.danger.color
        case .info:
            return Palette.UI.accent.color
        }
    }
}
