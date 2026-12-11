import Foundation

/// Client-only delivery status for optimistic user bubbles (not persisted / not from API).
enum MessageDeliveryState: Equatable, Sendable {
    /// Bytes / SSE request still in flight.
    case sending
    /// Hard failure — Retry anchors on this bubble; composer stays empty.
    case failed
}
