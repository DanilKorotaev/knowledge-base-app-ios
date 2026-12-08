import SwiftUI

/// Isolated text field so keystrokes do not rebuild the whole Structured UI tree.
struct StructuredUITextFieldNodeView: View {
    let node: KBStructuredUINode
    var isInteractive: Bool = true
    /// Not ObservedObject: keystrokes stay local; store writes are silent.
    var draftStore: StructuredUIDraftStore

    @State private var localText = ""
    @State private var didSeed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let label = node.label, !label.isEmpty {
                Text(label)
                    .font(.subheadline.weight(.semibold))
            }
            if isInteractive {
                TextField(node.placeholder ?? "", text: $localText)
                    .textFieldStyle(.roundedBorder)
                    .onAppear(perform: seedIfNeeded)
                    .onChange(of: localText) { _, newValue in
                        let limited = Self.limited(
                            newValue,
                            maxLength: node.maxLength
                        )
                        if limited != newValue {
                            localText = limited
                        }
                        draftStore.setText(id: node.id, limited)
                    }
            } else {
                Text(displayValue)
                    .foregroundStyle(
                        displayValue == "—"
                            ? Color.secondary
                            : Color.primary
                    )
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 10)
                    .background(Color.accentColor.opacity(0.12))
                    .clipShape(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
            }
        }
    }

    private var displayValue: String {
        let raw = draftStore.stringValue(node.id)
        if raw.isEmpty {
            return node.placeholder ?? "—"
        }
        return raw
    }

    private func seedIfNeeded() {
        guard !didSeed else { return }
        didSeed = true
        localText = draftStore.stringValue(node.id)
    }

    private static func limited(_ text: String, maxLength: Int?) -> String {
        guard let maxLength, maxLength > 0 else { return text }
        return String(text.prefix(maxLength))
    }
}
