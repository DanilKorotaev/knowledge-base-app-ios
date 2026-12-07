import SwiftUI

extension LoginView {
    var serverStep: some View {
        VStack(alignment: .leading, spacing: 0) {
            LoginBooksMark()
                .padding(.horizontal, LoginChrome.contentInset)

            Spacer().frame(height: 16)

            Text("auth.server_title")
                .font(.largeTitle.bold())
                .foregroundStyle(Palette.Text.primary.color)
                .padding(.horizontal, LoginChrome.contentInset)
                .accessibilityIdentifier("auth.server_title")

            Spacer().frame(height: 8)

            Text("auth.server_footer")
                .font(.subheadline)
                .foregroundStyle(Palette.Text.secondary.color)
                .padding(.horizontal, LoginChrome.contentInset)

            Spacer().frame(height: 28)

            LoginSectionLabel(title: "auth.server_section")
            Spacer().frame(height: 0)
            LoginCard {
                serverURLRow
            }

            Spacer().frame(height: 8)

            Text("auth.server_keyboard_hint")
                .font(.footnote)
                .foregroundStyle(Palette.Text.secondary.color)
                .padding(.horizontal, LoginChrome.contentInset)

            if !recentURLs.isEmpty {
                Spacer().frame(height: 28)
                LoginSectionLabel(title: "auth.server_recent")
                LoginCard {
                    ForEach(
                        Array(recentURLs.enumerated()),
                        id: \.element
                    ) { index, url in
                        if index > 0 { LoginCardDivider() }
                        recentRow(url)
                    }
                }
            }

            if let errorMessage {
                Spacer().frame(height: 16)
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundStyle(Palette.UI.danger.color)
                    .padding(.horizontal, LoginChrome.contentInset)
                    .accessibilityIdentifier("auth.error")
            }

            Spacer().frame(height: 32)

            LoginPrimaryButton(
                title: "auth.continue",
                isBusy: isBusy,
                enabled: ServerProbe.normalizeBaseURL(serverURL) != nil,
                accessibilityId: "auth.server_continue"
            ) {
                dismissKeyboard()
                Task { await continueFromServer() }
            }
        }
    }

    private var serverURLRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "globe")
                .foregroundStyle(Palette.Icon.primary.color.opacity(0.45))
                .frame(width: 24)
            TextField("auth.server_url_placeholder", text: $serverURL)
                .textContentType(.URL)
                .keyboardType(.URL)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .foregroundStyle(Palette.Text.primary.color)
                .focused($focusedField, equals: .serverURL)
                .accessibilityIdentifier("auth.server_url")
                .submitLabel(.continue)
                .onSubmit { Task { await continueFromServer() } }
        }
        .padding(.horizontal, 16)
        .frame(height: LoginChrome.fieldHeight)
    }

    private func recentRow(_ url: String) -> some View {
        Button {
            serverURL = url
            focusedField = .serverURL
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "clock.arrow.circlepath")
                    .foregroundStyle(
                        Palette.Icon.primary.color.opacity(0.45)
                    )
                    .frame(width: 24)
                Text(displayHost(for: url))
                    .foregroundStyle(Palette.Text.primary.color)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 16)
            .frame(height: LoginChrome.fieldHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(
            "auth.server_recent.\(displayHost(for: url))"
        )
    }
}
