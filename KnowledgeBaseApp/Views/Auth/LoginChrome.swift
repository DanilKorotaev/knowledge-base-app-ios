import SwiftUI

/// Shared chrome for the redesigned login flow (Figma `Screen / Login …`).
enum LoginChrome {
    static let contentInset: CGFloat = 20
    static let cardRadius: CGFloat = 14
    static let markSize: CGFloat = 56
    static let markRadius: CGFloat = 16
    static let fieldHeight: CGFloat = 52
    static let buttonHeight: CGFloat = 50
}

struct LoginBooksMark: View {
    var body: some View {
        ZStack {
            RoundedRectangle(
                cornerRadius: LoginChrome.markRadius,
                style: .continuous
            )
            .fill(Palette.Background.surface.color)

            Image(systemName: "books.vertical")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(Palette.Icon.accent.color)
        }
        .frame(
            width: LoginChrome.markSize,
            height: LoginChrome.markSize
        )
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("auth.books_mark")
        .accessibilityLabel(Text("auth.books_mark_label"))
    }
}

struct LoginSectionLabel: View {
    let title: LocalizedStringKey

    var body: some View {
        Text(title)
            .font(.footnote)
            .fontWeight(.semibold)
            .foregroundStyle(Palette.Text.secondary.color)
            .textCase(.uppercase)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, LoginChrome.contentInset + 16)
    }
}

struct LoginCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            content()
        }
        .background(Palette.Background.surface.color)
        .clipShape(
            RoundedRectangle(
                cornerRadius: LoginChrome.cardRadius,
                style: .continuous
            )
        )
        .padding(.horizontal, LoginChrome.contentInset)
    }
}

struct LoginCardDivider: View {
    var body: some View {
        Rectangle()
            .fill(Palette.UI.divider.color)
            .frame(height: 1)
    }
}

struct LoginPrimaryButton: View {
    let title: LocalizedStringKey
    let isBusy: Bool
    let enabled: Bool
    var accessibilityId: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                if isBusy {
                    ProgressView()
                        .tint(Palette.UI.onAccent.color)
                } else {
                    Text(title)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Palette.UI.onAccent.color)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: LoginChrome.buttonHeight)
            .background(Palette.UI.accent.color)
            .clipShape(
                RoundedRectangle(
                    cornerRadius: LoginChrome.cardRadius,
                    style: .continuous
                )
            )
        }
        .disabled(!enabled || isBusy)
        .opacity(enabled ? 1 : 0.5)
        .accessibilityIdentifier(accessibilityId ?? "auth.primary")
        .padding(.horizontal, LoginChrome.contentInset)
    }
}

struct LoginTelegramButton: View {
    let isBusy: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("auth.telegram_sign_in")
                .font(.body.weight(.semibold))
                .foregroundStyle(Palette.External.telegram.color)
                .frame(maxWidth: .infinity)
                .frame(height: LoginChrome.buttonHeight)
                .background(Palette.Background.surface.color)
                .clipShape(
                    RoundedRectangle(
                        cornerRadius: LoginChrome.cardRadius,
                        style: .continuous
                    )
                )
        }
        .disabled(isBusy)
        .accessibilityIdentifier("auth.telegram")
        .padding(.horizontal, LoginChrome.contentInset)
    }
}
