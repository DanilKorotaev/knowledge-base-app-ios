import SwiftUI

struct StructuredUIPanelView: View {
    let document: KBStructuredUIDocument
    var isSending: Bool = false
    var isInteractive: Bool = true
    var attachmentLoader: KBAttachmentLoaderProtocol?
    var onFullscreenImage: ((UIImage) -> Void)?
    var onAction: (String, String, [String: StructuredUIFormValue]?) -> Void
    /// Client-side actions from node `action` (navigation, alerts, chart detail).
    var onAppAction: ((KBAppAction, KBStructuredUINode) -> Void)?

    @State private var draftValues: [String: StructuredUIFormValue] = [:]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !document.isSupportedByClient {
                Label(
                    L10n.string("structured_ui.unsupported_schema"),
                    systemImage: "exclamationmark.triangle"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            } else {
                StructuredUINodeView(
                    node: document.screen,
                    isSending: isSending,
                    isInteractive: isInteractive,
                    attachmentLoader: attachmentLoader,
                    onFullscreenImage: onFullscreenImage,
                    draftValues: $draftValues,
                    onAction: onAction,
                    onAppAction: onAppAction
                )
                .opacity(isSending ? 0.72 : (isInteractive ? 1 : 0.85))
                .allowsHitTesting(isInteractive && !isSending)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.secondary.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("structured_ui.panel_a11y"))
        .accessibilityAddTraits(isSending ? .updatesFrequently : [])
        .onAppear {
            // Don't wipe user input when NavigationStack re-appears after pop (search → back).
            if draftValues.isEmpty {
                draftValues = StructuredUIFormDraft.seed(from: document)
            }
        }
        .onChange(of: document) { _, newDocument in
            let seeded = StructuredUIFormDraft.seed(from: newDocument)
            if draftValues.isEmpty {
                draftValues = seeded
                return
            }
            // Keep typed values; adopt new keys from a replaced document.
            var merged = seeded
            for (key, value) in draftValues {
                merged[key] = value
            }
            draftValues = merged
        }
    }
}
