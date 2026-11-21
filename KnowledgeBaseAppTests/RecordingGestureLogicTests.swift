import CoreGraphics
@testable import KnowledgeBaseApp
import XCTest

final class RecordingGestureLogicTests: XCTestCase {
    func testCancelWhenSwipeLeftPastThreshold() {
        let translation = CGSize(width: -70, height: 0)
        XCTAssertTrue(
            RecordingGestureLogic
                .shouldTriggerCancel(
                    translation: translation,
                    isLocked: false,
                    alreadyCancelled: false
                )
        )
        XCTAssertFalse(
            RecordingGestureLogic
                .shouldTriggerCancel(
                    translation: translation,
                    isLocked: true,
                    alreadyCancelled: false
                )
        )
        XCTAssertFalse(
            RecordingGestureLogic
                .shouldTriggerCancel(
                    translation: translation,
                    isLocked: false,
                    alreadyCancelled: true
                )
        )
    }

    func testLockWhenSwipeUpPastThreshold() {
        let translation = CGSize(width: 0, height: -60)
        XCTAssertTrue(
            RecordingGestureLogic
                .shouldTriggerLock(
                    translation: translation,
                    isLocked: false,
                    alreadyCancelled: false
                )
        )
        XCTAssertFalse(
            RecordingGestureLogic
                .shouldTriggerLock(
                    translation: translation,
                    isLocked: true,
                    alreadyCancelled: false
                )
        )
    }

    func testNoCancelWhenBarelyMoved() {
        let translation = CGSize(width: -10, height: -10)
        XCTAssertFalse(
            RecordingGestureLogic
                .shouldTriggerCancel(
                    translation: translation,
                    isLocked: false,
                    alreadyCancelled: false
                )
        )
    }
}
