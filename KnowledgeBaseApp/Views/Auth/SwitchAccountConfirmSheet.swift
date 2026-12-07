import SwiftUI

/// Confirm before switching (`Screen / Settings — Confirm switch`).
struct SwitchAccountConfirmSheet: View {
    let currentLogin: String
    let target: SavedAccount
    var onConfirm: () -> Void
    var onCancel: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                Text(
                    L10n.format(
                        "auth.switch_confirm_title_format",
                        target.login
                    )
                )
                .font(.body.weight(.semibold))
                .foregroundStyle(Palette.Text.primary.color)
                .multilineTextAlignment(.center)

                Text(
                    L10n.format(
                        "auth.switch_confirm_message_format",
                        currentLogin,
                        target.login
                    )
                )
                .font(.subheadline)
                .foregroundStyle(Palette.Text.secondary.color)
                .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 20)

            Divider().overlay(Palette.UI.divider.color)

            Button(action: onConfirm) {
                Text("auth.switch_action")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Palette.Text.link.color)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.plain)

            Divider().overlay(Palette.UI.divider.color)

            Button(action: onCancel) {
                Text("common.cancel")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Palette.Text.primary.color)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.plain)
        }
        .background(Palette.Background.elevated.color)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .padding(.horizontal, 8)
        .presentationDetents([.height(220)])
        .presentationDragIndicator(.hidden)
    }
}
