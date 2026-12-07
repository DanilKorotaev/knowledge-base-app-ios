import UIKit
import XCTest

/// Smoke UI coverage against in-app stub clients (`-UITesting`). No network / staging.
final class KnowledgeBaseAppUITests: XCTestCase {
    var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = [
            UITestRuntime.launchArgument,
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US"
        ]
        app.launch()
    }

    func testRootTabsExist() throws {
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 10), "Tab "
            + "bar should appear")

        XCTAssertTrue(tabBar.buttons["Chats"].exists)
        XCTAssertTrue(tabBar.buttons["Actions"].exists)
        XCTAssertTrue(tabBar.buttons["Settings"].exists)

        if tabBar.buttons["Overview"].exists {
            tabBar.buttons["Overview"].tap()
            XCTAssertTrue(
                app.navigationBars["Overview"].waitForExistence(timeout: 5)
            )
        }

        tabBar.buttons["Actions"].tap()
        let actionsNav = app.navigationBars["Actions"]
        let empty = app.staticTexts["No actions yet"]
        XCTAssertTrue(
            actionsNav.waitForExistence(timeout: 5)
                || empty.waitForExistence(timeout: 5),
            "Actions tab should render"
        )

        tabBar.buttons["Settings"].tap()
        XCTAssertTrue(
            app.navigationBars["Settings"].waitForExistence(timeout: 5)
        )

        tabBar.buttons["Chats"].tap()
        let chatsNav = app.navigationBars["Knowledge Base"]
        XCTAssertTrue(chatsNav.waitForExistence(timeout: 5))
        XCTAssertTrue(app.tabBars.firstMatch.exists)
        XCTAssertFalse(app.navigationBars.buttons["Back"].exists)
        XCTAssertFalse(
            app.buttons["common.refresh"].exists
                || app.buttons["Refresh"].exists
        )
        XCTAssertTrue(app.buttons["main.more"].exists)

        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        let prompt = (search.placeholderValue ?? "")
            + " "
            + ((search.value as? String) ?? "")
        XCTAssertTrue(
            prompt.localizedCaseInsensitiveContains("Session name"),
            "Search prompt should be Session name, got: \(prompt)"
        )

        let demoRow = app
            .descendants(matching: .any)["session.row.demo-session"]
        XCTAssertTrue(demoRow.waitForExistence(timeout: 5))
        let subtitle = demoRow.label
        XCTAssertFalse(
            subtitle.localizedCaseInsensitiveContains("Knowledge base")
        )
        XCTAssertFalse(
            subtitle.localizedCaseInsensitiveContains("Chat only")
        )
        demoRow.tap()
        XCTAssertTrue(
            app.navigationBars["Demo session"].waitForExistence(timeout: 8)
        )
        XCTAssertFalse(app.tabBars.firstMatch.exists)
        XCTAssertTrue(app.navigationBars.buttons.firstMatch.exists)
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 5))
    }

    func testOpenDemoSessionShowsMessages() throws {
        let demoRow = app
            .descendants(matching: .any)["session.row.demo-session"]
        XCTAssertTrue(demoRow.waitForExistence(timeout: 10), "Stub "
            + "store should seed Demo session row")
        demoRow.tap()

        // Navigation title is the session title once pushed.
        XCTAssertTrue(
            app.navigationBars["Demo session"].waitForExistence(timeout: 8),
            "Demo session chat should open"
        )

        let summary = app.staticTexts
            .containing(NSPredicate(format: "label "
                + "CONTAINS[c] %@", "Summary")).firstMatch
        XCTAssertTrue(summary.waitForExistence(timeout: 8), "Demo "
            + "messages should stay visible in the chat list")
    }

    func testOverviewListsDemoSummaryBoard() throws {
        openOverviewTab()

        let row = app.descendants(matching: .any)["board.row.demo-kpi"]
        XCTAssertTrue(row.waitForExistence(timeout: 10), "Stub "
            + "Overview should list demo-kpi")

        XCTAssertTrue(
            app.staticTexts["Demo: summary"].waitForExistence(timeout: 3)
        )
        // List cell metrics from DemoBoardsCatalog.
        XCTAssertTrue(app.staticTexts["Total"].exists
            || app.staticTexts.containing(NSPredicate(format: "label "
                + "CONTAINS %@", "12 450"))
                .firstMatch.exists)
        // Jobs board belongs on Actions — not Overview.
        XCTAssertFalse(
            app.descendants(matching: .any)["board.row.demo-active-jobs"].exists
        )
    }

    func testOpenDemoSummaryBoardShowsStructuredUI() throws {
        openOverviewTab()

        let row = app.descendants(matching: .any)["board.row.demo-kpi"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()

        XCTAssertTrue(
            app.navigationBars["Demo: summary"].waitForExistence(timeout: 8),
            "Board detail should open"
        )
        XCTAssertTrue(
            app.descendants(matching: .any)["board.detail.demo-kpi"]
                .waitForExistence(timeout: 5)
                || app.staticTexts["Demo summary"].waitForExistence(timeout: 5)
        )
        XCTAssertTrue(
            app.staticTexts["Demo summary"].waitForExistence(timeout: 5)
        )
        XCTAssertTrue(
            app.staticTexts
                .containing(NSPredicate(format: "label CONTAINS %@", "12 450"))
                .firstMatch
                .waitForExistence(timeout: 5)
        )
        XCTAssertTrue(
            app.staticTexts["Recent rows"].waitForExistence(timeout: 5)
                || app.staticTexts["Alpha"].waitForExistence(timeout: 5)
        )
    }

    func testActionsTabShowsDemoJobsBoard() throws {
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: 10))
        tabBar.buttons["Actions"].tap()

        XCTAssertTrue(
            app.navigationBars["Actions"].waitForExistence(timeout: 5)
        )

        let section = app
            .descendants(matching: .any)["actions.section.demo-active-jobs"]
        XCTAssertTrue(
            section.waitForExistence(timeout: 10)
                || app.staticTexts["Active jobs"].waitForExistence(timeout: 10),
            "Actions stub should render demo jobs document"
        )
        XCTAssertTrue(
            app.staticTexts["Active jobs"].waitForExistence(timeout: 5)
        )
        XCTAssertTrue(
            app.buttons["Cancel demo job"].waitForExistence(timeout: 5)
                || app.staticTexts["Cancel demo job"]
                    .waitForExistence(timeout: 5)
        )
    }
}

extension XCUIElement {
    func wait(
        for keyPath: KeyPath<XCUIElement, Bool>,
        toEqual expected: Bool,
        timeout: TimeInterval
    ) -> Bool {
        let predicate = NSPredicate { _, _ in
            self[keyPath: keyPath] == expected
        }
        let expectation
            = XCTNSPredicateExpectation(predicate: predicate, object: nil)
        return XCTWaiter()
            .wait(for: [expectation], timeout: timeout) == .completed
    }
}
