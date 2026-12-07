import Foundation

enum SyncRefreshPresentation {
    /// Keep Updating visible briefly so pull-to-refresh does not flash.
    static let minimumRefreshingDuration: TimeInterval = 1.6

    static func ensureMinimumDwell(since start: Date) async {
        let elapsed = Date().timeIntervalSince(start)
        let remaining = minimumRefreshingDuration - elapsed
        guard remaining > 0 else { return }
        try? await Task.sleep(
            nanoseconds: UInt64(remaining * 1_000_000_000)
        )
    }
}
