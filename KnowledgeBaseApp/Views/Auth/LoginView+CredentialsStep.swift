import SwiftUI

extension LoginView {
    var credentialsStep: some View {
        VStack(alignment: .leading, spacing: 0) {
            LoginBooksMark()
                .padding(.horizontal, LoginChrome.contentInset)

            Spacer().frame(height: 16)

            Text(credentialsTitle)
                .font(.largeTitle.bold())
                .foregroundStyle(Palette.Text.primary.color)
                .padding(.horizontal, LoginChrome.contentInset)
                .accessibilityIdentifier("auth.credentials_title")

            Spacer().frame(height: 8)

            serverContextRow

            Spacer().frame(height: 28)

            LoginSectionLabel(title: "auth.account_section")
            LoginCard {
                loginRow
                LoginCardDivider()
                passwordRow
                if mode == .register {
                    LoginCardDivider()
                    emailRow
                }
            }

            if mode == .register {
                registerPasswordTools
            }

            Spacer().frame(height: 8)

            Text(
                mode == .register
                    ? "auth.register_password_footer"
                    : "auth.sign_in_autofill_footer"
            )
            .font(.footnote)
            .foregroundStyle(Palette.Text.secondary.color)
            .padding(.horizontal, LoginChrome.contentInset)

            if let errorMessage {
                Spacer().frame(height: 16)
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundStyle(Palette.UI.danger.color)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, LoginChrome.contentInset)
                    .accessibilityIdentifier("auth.error")
            }

            Spacer().frame(height: 32)

            LoginPrimaryButton(
                title: mode == .register
                    ? "auth.create_account"
                    : "auth.sign_in",
                isBusy: isBusy,
                enabled: canSubmitCredentials,
                accessibilityId: "auth.submit"
            ) {
                dismissKeyboard()
                Task { await submitCredentials() }
            }

            if telegramAppLogin && mode == .signIn {
                LoginTelegramButton(isBusy: isBusy) {
                    dismissKeyboard()
                    Task { await signInWithTelegram() }
                }
            }

            if openSignup {
                modeToggle
            }
        }
    }

    private var credentialsTitle: LocalizedStringKey {
        mode == .register ? "auth.register" : "auth.title"
    }

    private var serverContextRow: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(
                confirmedBaseURL?.host
                    ?? confirmedBaseURL?.absoluteString
                    ?? ""
            )
            .font(.subheadline)
            .foregroundStyle(Palette.Text.secondary.color)
            .lineLimit(1)

            Spacer(minLength: 8)

            Button("auth.change_server") {
                step = .server
                errorMessage = nil
                dismissKeyboard()
            }
            .font(.subheadline)
            .foregroundStyle(Palette.Text.link.color)
            .accessibilityIdentifier("auth.change_server")
        }
        .padding(.horizontal, LoginChrome.contentInset)
    }

    private var loginRow: some View {
        TextField("auth.login", text: $login)
            .textContentType(.username)
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
            .foregroundStyle(Palette.Text.primary.color)
            .focused($focusedField, equals: .login)
            .accessibilityIdentifier("auth.login")
            .submitLabel(.next)
            .onSubmit { focusedField = .password }
            .padding(.horizontal, 16)
            .frame(height: LoginChrome.fieldHeight)
    }

    private var passwordRow: some View {
        HStack(spacing: 8) {
            Group {
                if isPasswordVisible {
                    TextField("auth.password", text: $password)
                        .textContentType(
                            mode == .register ? .newPassword : .password
                        )
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                } else {
                    SecureField("auth.password", text: $password)
                        .textContentType(
                            mode == .register ? .newPassword : .password
                        )
                }
            }
            .foregroundStyle(Palette.Text.primary.color)
            .focused($focusedField, equals: .password)
            .accessibilityIdentifier("auth.password")
            .submitLabel(.go)
            .onSubmit { Task { await submitCredentials() } }

            Button {
                isPasswordVisible.toggle()
            } label: {
                Image(
                    systemName: isPasswordVisible ? "eye.slash" : "eye"
                )
                .foregroundStyle(
                    Palette.Icon.primary.color.opacity(0.45)
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(
                Text(
                    isPasswordVisible
                        ? "auth.hide_password"
                        : "auth.show_password"
                )
            )
            .accessibilityIdentifier("auth.toggle_password_visibility")
        }
        .padding(.horizontal, 16)
        .frame(height: LoginChrome.fieldHeight)
    }

    private var emailRow: some View {
        TextField("auth.email_optional", text: $email)
            .textContentType(.emailAddress)
            .keyboardType(.emailAddress)
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
            .foregroundStyle(Palette.Text.primary.color)
            .focused($focusedField, equals: .email)
            .accessibilityIdentifier("auth.email")
            .padding(.horizontal, 16)
            .frame(height: LoginChrome.fieldHeight)
    }

    private var registerPasswordTools: some View {
        HStack {
            Button("auth.generate_password") {
                password = PasswordGenerator.make()
                isPasswordVisible = true
                didCopyPassword = false
            }
            .font(.subheadline)
            .foregroundStyle(Palette.Text.link.color)
            .accessibilityIdentifier("auth.generate_password")

            Spacer()

            if !password.isEmpty {
                Button(
                    didCopyPassword
                        ? "auth.password_copied"
                        : "auth.copy_password"
                ) {
                    copyPassword()
                }
                .font(.subheadline)
                .foregroundStyle(Palette.Text.link.color)
                .accessibilityIdentifier("auth.copy_password")
            }
        }
        .padding(.horizontal, LoginChrome.contentInset)
        .padding(.top, 8)
    }

    private var modeToggle: some View {
        Button {
            mode = mode == .signIn ? .register : .signIn
            if mode == .signIn {
                isPasswordVisible = false
            }
            errorMessage = nil
        } label: {
            Text(
                mode == .signIn
                    ? "auth.register"
                    : "auth.sign_in"
            )
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Palette.Text.link.color)
            .frame(maxWidth: .infinity)
            .padding(.top, 16)
        }
        .accessibilityIdentifier("auth.mode")
        .padding(.horizontal, LoginChrome.contentInset)
    }
}
