import Foundation

/// Form draft for Structured UI panels.
/// Text edits mutate `values` without publishing so typing does not rebuild the tree.
@MainActor
final class StructuredUIDraftStore: ObservableObject {
    private(set) var values: [String: StructuredUIFormValue] = [:]
    /// Bumped for checkbox / radio / picker / date changes that need sibling refresh.
    @Published private(set) var controlEpoch: UInt = 0

    func replaceAll(_ newValues: [String: StructuredUIFormValue]) {
        values = newValues
        controlEpoch &+= 1
    }

    func mergeSeed(_ seeded: [String: StructuredUIFormValue]) {
        if values.isEmpty {
            replaceAll(seeded)
            return
        }
        var merged = seeded
        for (key, value) in values {
            merged[key] = value
        }
        values = merged
        controlEpoch &+= 1
    }

    /// Silent write — TextField keystrokes.
    func setText(id: String, _ text: String) {
        values[id] = .string(text)
    }

    /// Control write — refreshes interactive chrome that depends on the value.
    func setControl(id: String, _ value: StructuredUIFormValue) {
        values[id] = value
        controlEpoch &+= 1
    }

    func boolValue(_ id: String) -> Bool {
        values[id]?.boolValue ?? false
    }

    func stringValue(_ id: String) -> String {
        values[id]?.stringValue ?? ""
    }
}
