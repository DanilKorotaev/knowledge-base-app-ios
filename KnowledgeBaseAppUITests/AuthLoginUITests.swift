import XCTest

final class AuthLoginUITests: XCTestCase {
    /// Server-first login; credentials only after continue / launch override.
    func testLoginScreenShowsServerAndCredentials() throws {
        let app = launchLoginGate()

        XCTAssertTrue(
            app.otherElements["auth.books_mark"]
                .waitForExistence(timeout: 10)
                || app.images["auth.books_mark"].waitForExistence(timeout: 2)
                || app.descendants(matching: .any)["auth.books_mark"]
                    .waitForExistence(timeout: 2)
        )
        let serverTitle = app.staticTexts["auth.server_title"]
        let serverAddress = app.staticTexts["Server address"]
        XCTAssertTrue(
            serverTitle.waitForExistence(timeout: 5)
                || serverAddress.waitForExistence(timeout: 2)
        )
        XCTAssertTrue(app.textFields["auth.server_url"].exists)
        XCTAssertTrue(app.buttons["auth.server_continue"].exists)

        // Credentials are on step 2 — not visible until the server is confirmed.
        XCTAssertFalse(app.textFields["auth.login"].exists)
        XCTAssertFalse(app.secureTextFields["auth.password"].exists)
        XCTAssertFalse(app.buttons["auth.submit"].exists)
    }

    func testCredentialsStepShowsBooksPasswordEyeAndTelegram() throws {
        let app = launchLoginGate(
            extra: [UITestRuntime.loginCredentialsArgument]
        )

        XCTAssertTrue(
            app.descendants(matching: .any)["auth.books_mark"]
                .waitForExistence(timeout: 10)
        )
        XCTAssertTrue(app.textFields["auth.login"].waitForExistence(timeout: 5))
        XCTAssertTrue(
            app.secureTextFields["auth.password"].exists
                || app.textFields["auth.password"].exists
        )
        XCTAssertTrue(
            app.buttons["auth.toggle_password_visibility"].exists
        )
        XCTAssertFalse(app.buttons["Show"].exists)
        XCTAssertTrue(app.buttons["auth.telegram"].exists)
        XCTAssertTrue(app.buttons["auth.submit"].exists)
    }

    func testRegisterStepShowsTitleAndCreateAccount() throws {
        let app = launchLoginGate(
            extra: [UITestRuntime.loginRegisterArgument]
        )

        XCTAssertTrue(
            app.staticTexts["Register"].waitForExistence(timeout: 10)
                || app.staticTexts["auth.credentials_title"]
                    .waitForExistence(timeout: 2)
        )
        XCTAssertTrue(app.buttons["auth.submit"].exists)
        XCTAssertTrue(
            app.buttons["Create account"].exists
                || app.buttons["auth.submit"].label
                    .localizedCaseInsensitiveContains("create")
        )
        XCTAssertTrue(app.textFields["auth.email"].exists)
        XCTAssertFalse(app.buttons["auth.telegram"].exists)
    }

    private func launchLoginGate(
        extra: [String] = []
    ) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            UITestRuntime.launchArgument,
            UITestRuntime.forceLoginGateArgument,
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US"
        ] + extra
        app.launch()
        return app
    }
}
