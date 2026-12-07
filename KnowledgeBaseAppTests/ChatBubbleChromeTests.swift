@testable import KnowledgeBaseApp
import SwiftUI
import XCTest

final class ChatBubbleChromeTests: XCTestCase {
    func testOutgoingRecolorPreservesText() {
        var attributed = AttributedString("hello")
        attributed.foregroundColor = .black
        let recolored = ChatBubbleChrome.outgoing.recolor(attributed)
        XCTAssertEqual(String(recolored.characters), "hello")
        XCTAssertFalse(recolored.runs.isEmpty)
    }

    func testIncomingRecolorPreservesText() {
        let attributed = AttributedString("world")
        let recolored = ChatBubbleChrome.incoming.recolor(attributed)
        XCTAssertEqual(String(recolored.characters), "world")
        XCTAssertFalse(recolored.runs.isEmpty)
    }

    func testChromeSurfacesResolve() {
        XCTAssertNotNil(ChatBubbleChrome.outgoing.primaryText)
        XCTAssertNotNil(ChatBubbleChrome.incoming.secondaryText)
        XCTAssertNotNil(ChatBubbleChrome.outgoing.controlFill)
        XCTAssertNotNil(ChatBubbleChrome.incoming.chipBackground)
    }
}
