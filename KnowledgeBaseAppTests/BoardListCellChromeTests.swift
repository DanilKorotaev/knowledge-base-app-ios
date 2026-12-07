@testable import KnowledgeBaseApp
import SwiftUI
import XCTest

final class BoardListCellChromeTests: XCTestCase {
    func testMetricsPreferValueAboveLabel() {
        let board = KBBoard(
            id: "metrics-order",
            title: "Fuel",
            listCell: KBBoardListCell(
                title: "Fuel",
                subtitle: "Read only",
                metrics: [
                    KBBoardListMetric(label: "This month", value: "0 ₽"),
                    KBBoardListMetric(label: "Total", value: "197 072 ₽")
                ]
            )
        )
        let metrics = board.listCell?.metrics ?? []
        XCTAssertEqual(metrics.first?.value, "0 ₽")
        XCTAssertEqual(metrics.first?.label, "This month")
        XCTAssertEqual(metrics.count, 2)
    }

    func testArchiveCellHidesChevronFlag() {
        let board = KBBoard(id: "a", title: "Archived")
        // Compile-time API check: archive / edit pass showsChevron: false.
        _ = BoardListCellView(board: board, showsChevron: false)
        _ = BoardListCellView(board: board, showsChevron: true)
    }
}
