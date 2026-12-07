import UIKit
import XCTest

extension KnowledgeBaseAppUITests {
    func testNewSessionSendTextShowsUserAndStubReply() throws {
        openNewSessionFromMoreMenu()

        XCTAssertTrue(
            app.navigationBars["New session"].waitForExistence(timeout: 8),
            "Local draft chat should open"
        )

        let plus = app.descendants(matching: .any)["composer.attach"]
        XCTAssertTrue(plus.waitForExistence(timeout: 5))
        plus.tap()
        let photos = app.descendants(matching: .any)
            .matching(
                NSPredicate(
                    format: "label CONTAINS[c] %@",
                    "Photos"
                )
            )
            .firstMatch
        let files = app.descendants(matching: .any)
            .matching(
                NSPredicate(format: "label CONTAINS[c] %@", "Files")
            )
            .firstMatch
        XCTAssertTrue(
            photos.waitForExistence(timeout: 4)
                || files.waitForExistence(timeout: 1),
            "Plus menu should list media options"
        )
        // Dismiss menu.
        app
            .coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15))
            .tap()

        let field = composerTextField()
        XCTAssertTrue(field.waitForExistence(timeout: 8), "Composer text field")
        enterComposerText(field, "UI test ping")

        let send = app.buttons["composer.send"]
        XCTAssertTrue(send.waitForExistence(timeout: 5))
        XCTAssertTrue(
            send.wait(for: \.isEnabled, toEqual: true, timeout: 5),
            "Send should enable after text is entered"
        )
        send.tap()

        let userBubble = app.staticTexts["UI test ping"]
        XCTAssertTrue(userBubble.waitForExistence(timeout: 8), "User "
            + "message should appear")
        // Outgoing timestamp sits outside the bubble (HH:mm or "d MMM, HH:mm").
        let timeLabel = app.staticTexts.matching(
            NSPredicate(
                format: "label MATCHES %@",
                #"^\d{1,2}:\d{2}$|^.+, \d{1,2}:\d{2}$"#
            )
        ).firstMatch
        XCTAssertTrue(
            timeLabel.waitForExistence(timeout: 5),
            "Outgoing message should show a timestamp outside the bubble"
        )

        let stubReply = app.staticTexts.containing(
            NSPredicate(format: "label CONTAINS %@", "Stub reply")
        ).firstMatch
        XCTAssertTrue(stubReply.waitForExistence(timeout: 10), "Stub "
            + "assistant reply should appear")
        let outgoingId = "chat.message.user"
        XCTAssertFalse(
            stubReply.identifier.contains(outgoingId),
            "Stub reply should not be an outgoing bubble"
        )
    }

    func openNewSessionFromMoreMenu() {
        let more = app.buttons["main.more"]
        XCTAssertTrue(more.waitForExistence(timeout: 10))
        more.tap()
        let newSession = app.buttons["main.newSession"]
        XCTAssertTrue(newSession.waitForExistence(timeout: 5))
        newSession.tap()
    }

    func openOverviewTab() {
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 10))
        let overview = tabBar.buttons["Overview"]
        XCTAssertTrue(overview.waitForExistence(timeout: 5), "Overview "
            + "tab should be enabled by default")
        overview.tap()
        XCTAssertTrue(
            app.navigationBars["Overview"].waitForExistence(timeout: 5)
        )
    }

    func composerTextField() -> XCUIElement {
        let byId = app.descendants(matching: .any)["composer.textField"]
        if byId.waitForExistence(timeout: 2) {
            return byId
        }
        return app.textViews.firstMatch
    }

    /// UITextView + SwiftUI often refuses XCTest keyboard focus; paste is more reliable.
    func enterComposerText(_ field: XCUIElement, _ text: String) {
        UIPasteboard.general.string = text
        field
            .coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .tap()
        field.press(forDuration: 1.0)
        let paste = app.menuItems["Paste"].firstMatch
        if paste.waitForExistence(timeout: 3) {
            paste.tap()
            return
        }
        // Last resort: type into the app (works when software keyboard is up).
        if app.keyboards.firstMatch.waitForExistence(timeout: 2) {
            app.typeText(text)
        } else {
            XCTFail("Could not paste or type into composer")
        }
    }
}
