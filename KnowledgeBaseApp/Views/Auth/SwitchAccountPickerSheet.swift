import SwiftUI

/// Bottom sheet listing other saved accounts (`Screen / Settings — Switch`).
struct SwitchAccountPickerSheet: View {
    let accounts: [SavedAccount]
    var onSelect: (SavedAccount) -> Void
    var onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("auth.switch_account")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Palette.Text.secondary.color)
                .frame(maxWidth: .infinity, alignment: .leading)

            VStack(spacing: 0) {
                ForEach(
                    Array(accounts.enumerated()),
                    id: \.element.id
                ) { index, account in
                    Button {
                        onSelect(account)
                    } label: {
                        HStack {
                            Text(account.login)
                                .foregroundStyle(Palette.Text.primary.color)
                            Spacer()
                            Text(hostLabel(account))
                                .foregroundStyle(Palette.Text.secondary.color)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if index < accounts.count - 1 {
                        Divider()
                            .overlay(Palette.UI.divider.color)
                            .padding(.leading, 16)
                    }
                }
            }
            .background(Palette.Background.surface.color)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            Button(role: .cancel, action: onCancel) {
                Text("common.cancel")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Palette.Text.primary.color)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Palette.Background.surface.color)
                    .clipShape(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .background(Palette.Background.surface.color)
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }

    private func hostLabel(_ account: SavedAccount) -> String {
        URL(string: account.apiBaseURL)?.host ?? account.apiBaseURL
    }
}
