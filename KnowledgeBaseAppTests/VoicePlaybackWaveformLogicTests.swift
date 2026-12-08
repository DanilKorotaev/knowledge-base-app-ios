@testable import KnowledgeBaseApp
import XCTest

final class VoicePlaybackWaveformLogicTests: XCTestCase {
    func testIdleProgressFillsNoBars() {
        for index in 0 ..< 14 {
            XCTAssertFalse(
                VoicePlaybackWaveformLogic.isBarFilled(
                    index: index,
                    count: 14,
                    progress: 0
                )
            )
        }
    }

    func testHalfProgressFillsLeadingBarsOnly() {
        XCTAssertTrue(
            VoicePlaybackWaveformLogic.isBarFilled(
                index: 0,
                count: 10,
                progress: 0.5
            )
        )
        XCTAssertTrue(
            VoicePlaybackWaveformLogic.isBarFilled(
                index: 4,
                count: 10,
                progress: 0.5
            )
        )
        XCTAssertFalse(
            VoicePlaybackWaveformLogic.isBarFilled(
                index: 5,
                count: 10,
                progress: 0.5
            )
        )
    }
}
