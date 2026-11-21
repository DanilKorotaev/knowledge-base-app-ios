@testable import KnowledgeBaseApp
import XCTest

@MainActor
final class KBAppActionCenterTests: XCTestCase {
    override func setUp() {
        super.setUp()
        resetCenter()
    }

    override func tearDown() {
        resetCenter()
        super.tearDown()
    }

    func testOpenSessionSetsChatTabAndIgnoresBlankId() {
        let center = KBAppActionCenter.shared
        center.perform(.openSession(id: "  session-1  "))
        XCTAssertEqual(center.pendingTab, .sessions)
        XCTAssertEqual(center.pendingSessionId, "session-1")

        center.perform(KBAppAction(type: "open_session", sessionId: "   "))
        XCTAssertEqual(center.pendingSessionId, "session-1")
        center.clearPendingSession()
        XCTAssertNil(center.pendingSessionId)
    }

    func testOpenBoardSetsOverviewTab() {
        let center = KBAppActionCenter.shared
        center.perform(.openBoard(id: "board-9"))
        XCTAssertEqual(center.pendingTab, .boards)
        XCTAssertEqual(center.pendingBoardId, "board-9")
        center.clearPendingBoard()
        XCTAssertNil(center.pendingBoardId)
    }

    func testOpenTabResolvesKnownTabs() {
        let center = KBAppActionCenter.shared
        center.perform(.openTab("Health"))
        XCTAssertEqual(center.pendingTab, .health)
        center.perform(.openTab("nope"))
        XCTAssertNil(center.pendingTab)
    }

    func testComposeCameraDropsBlankFields() {
        let center = KBAppActionCenter.shared
        center.perform(.composeCamera(sessionId: " sess ", message: "  "))
        XCTAssertEqual(center.pendingTab, .sessions)
        XCTAssertEqual(center.pendingComposeCamera?.sessionId, "sess")
        XCTAssertNil(center.pendingComposeCamera?.message)
        center.clearPendingComposeCamera()
        XCTAssertNil(center.pendingComposeCamera)
    }

    func testAlertRequiresTextAndRemoteUIRequiresURL() {
        let center = KBAppActionCenter.shared
        center.perform(.alert(title: "  ", message: " "))
        XCTAssertNil(center.pendingAlert)

        center.perform(.alert(title: "Saved", message: ""))
        XCTAssertEqual(center.pendingAlert?.title, "Saved")
        center.clearPendingAlert()
        XCTAssertNil(center.pendingAlert)

        center.perform(KBAppAction(type: "remote_ui", url: "  "))
        XCTAssertNil(center.pendingRemoteUI)
        center.perform(.remoteUI(url: "https://kb.example/ui", title: "  "))
        XCTAssertEqual(center.pendingTab, .actions)
        XCTAssertEqual(center.pendingRemoteUI?.url, "https://kb.example/ui")
        XCTAssertNil(center.pendingRemoteUI?.title)
        center.clearPendingRemoteUI()
        XCTAssertNil(center.pendingRemoteUI)
    }

    func testDebugShareAndUnknownActions() {
        let center = KBAppActionCenter.shared
        center.perform(.openDebugMenu)
        center.perform(.shareLogs)
        XCTAssertTrue(center.pendingOpenDebugMenu)
        XCTAssertTrue(center.pendingShareLogs)

        center.perform(.openChartDetail(chartId: "chart"))
        center.perform(KBAppAction(type: "future_action"))
        XCTAssertNil(center.pendingSessionId)
        XCTAssertNil(center.pendingBoardId)
    }

    private func resetCenter() {
        let center = KBAppActionCenter.shared
        center.pendingSessionId = nil
        center.pendingBoardId = nil
        center.pendingTab = nil
        center.pendingAlert = nil
        center.pendingOpenDebugMenu = false
        center.pendingShareLogs = false
        center.pendingComposeCamera = nil
        center.pendingRemoteUI = nil
    }
}
