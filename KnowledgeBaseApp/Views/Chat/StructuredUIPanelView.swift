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

    @StateObject private var draftStore = StructuredUIDraftStore()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !document.isSupportedByClient {
                Label(
                    L10n.string("structured_ui.unsupported_schema"),
                    systemImage: "exclamationmark.triangle"
                )
                .font(.caption)
                .foregroundStyle(Palette.Text.secondary.color)
            } else {
                StructuredUINodeView(
                    node: document.screen,
                    isSending: isSending,
                    isInteractive: isInteractive,
                    attachmentLoader: attachmentLoader,
                    onFullscreenImage: onFullscreenImage,
                    draftStore: draftStore,
                    onAction: onAction,
                    onAppAction: onAppAction
                )
                .opacity(isSending ? 0.72 : (isInteractive ? 1 : 0.85))
                .allowsHitTesting(isInteractive && !isSending)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("structured_ui.panel_a11y"))
        .accessibilityAddTraits(isSending ? .updatesFrequently : [])
        .onAppear {
            if draftStore.values.isEmpty {
                draftStore.replaceAll(
                    StructuredUIFormDraft.seed(from: document)
                )
            }
        }
        .onChange(of: document) { _, newDocument in
            draftStore.mergeSeed(
                StructuredUIFormDraft.seed(from: newDocument)
            )
        }
    }
}
