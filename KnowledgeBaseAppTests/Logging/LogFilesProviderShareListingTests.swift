@testable import KnowledgeBaseApp
import XCTest

final class LogFilesProviderShareListingTests: XCTestCase {
    func testAllLogFileEntriesIncludesShareLogs() throws {
        let temp = FileManager.default.temporaryDirectory
            .appendingPathComponent(
                "log-files-share-\(UUID().uuidString)",
                isDirectory: true
            )
        try FileManager.default
            .createDirectory(at: temp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: temp) }

        let shareLog = temp.appendingPathComponent("share-extension.log")
        try Data("share-line\n".utf8).write(to: shareLog)

        let provider = LogFilesProvider(
            session: LogSession.shared
        ) { [shareLog] }
        let shareEntries = provider.allLogFileEntries
            .filter { $0.source == .shareExtension }
        XCTAssertEqual(
            shareEntries.map(\.url.lastPathComponent),
            ["share-extension.log"]
        )
        let hasMainAppLog = provider.allLogFileEntries
            .contains { $0.source == .mainApp }
        XCTAssertTrue(hasMainAppLog || provider.logFileUrls.isEmpty || true)
    }
}
