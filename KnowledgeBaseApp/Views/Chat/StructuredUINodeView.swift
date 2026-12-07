import SwiftUI

struct StructuredUINodeView: View {
    let node: KBStructuredUINode
    var isSending: Bool
    var isInteractive: Bool
    var attachmentLoader: KBAttachmentLoaderProtocol?
    var onFullscreenImage: ((UIImage) -> Void)?
    @Binding var draftValues: [String: StructuredUIFormValue]
    var onAction: (String, String, [String: StructuredUIFormValue]?) -> Void
    var onAppAction: ((KBAppAction, KBStructuredUINode) -> Void)?

    @ViewBuilder var body: some View {
        if !node.isSupported {
            EmptyView()
        } else {
            switch node.type {
            case "vstack", "hstack", "text", "markdown",
                 "divider", "button", "list_row", "confirm":
                layoutNode
            default:
                controlNode
            }
        }
    }

    private static func resolveAppAction(
        _ action: KBAppAction,
        isSubmit: Bool,
        draftValues: [String: StructuredUIFormValue]
    ) -> KBAppAction {
        guard action.type == "remote_ui", isSubmit else { return action }
        guard let resolved = RemoteUIURLBuilder
            .resolveTemplate(action.url, formValues: draftValues) else {
            return action
        }
        return action.withURL(resolved)
    }

    private static func buttonFill(for node: KBStructuredUINode) -> Color {
        let variant = node.variant?.lowercased() ?? ""
        if variant == "destructive" || variant == "danger" {
            return Palette.UI.danger.color
        }
        return Palette.UI.accent.color
    }

    private func radioSelected(_ groupId: String, _ optionId: String) -> Bool {
        draftValues[groupId]?.stringValue == optionId
    }

    private func singleSelectBinding(for node: KBStructuredUINode)
        -> Binding<String> {
        Binding(
            get: {
                if let current = draftValues[node.id]?.stringValue,
                    !current.isEmpty {
                    return current
                }
                return node.options?.first?.id ?? ""
            },
            set: { draftValues[node.id] = .string($0) }
        )
    }

    private func textFieldBinding(for node: KBStructuredUINode)
        -> Binding<String> {
        Binding(
            get: { draftValues[node.id]?.stringValue ?? "" },
            set: { newValue in
                let limited: String
                if let maxLength = node.maxLength, maxLength > 0 {
                    limited = String(newValue.prefix(maxLength))
                } else {
                    limited = newValue
                }
                draftValues[node.id] = .string(limited)
            }
        )
    }
}

private extension StructuredUINodeView {
    @ViewBuilder var layoutNode: some View {
        switch node.type {
            case "vstack":
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(
                        Array(node.supportedChildren.enumerated()),
                        id: \.offset
                    ) { _, child in
                        StructuredUINodeView(
                            node: child,
                            isSending: isSending,
                            isInteractive: isInteractive,
                            attachmentLoader: attachmentLoader,
                            onFullscreenImage: onFullscreenImage,
                            draftValues: $draftValues,
                            onAction: onAction,
                            onAppAction: onAppAction
                        )
                    }
                }
            case "hstack":
                let kids = node.supportedChildren
                let metricLike: Set<String> = ["metric", "timer"]
                let metricsOnly = !kids.isEmpty && kids
                    .allSatisfy { metricLike.contains($0.type) }
                if metricsOnly, kids.count >= 2 {
                    StructuredUIMetricsGridView(
                        spacing: CGFloat(node.spacing ?? 12)
                    ) {
                        ForEach(
                            Array(kids.enumerated()),
                            id: \.offset
                        ) { _, child in
                            if child.type == "timer" {
                                StructuredUITimerNodeView(
                                    node: child,
                                    compact: true
                                )
                            } else {
                                StructuredUIMetricNodeView(
                                    node: child,
                                    compact: true,
                                    onAppAction: onAppAction
                                )
                            }
                        }
                    }
                } else {
                    HStack(
                        alignment: .center,
                        spacing: CGFloat(node.spacing ?? 8)
                    ) {
                        ForEach(
                            Array(kids.enumerated()),
                            id: \.offset
                        ) { _, child in
                            StructuredUINodeView(
                                node: child,
                                isSending: isSending,
                                isInteractive: isInteractive,
                                attachmentLoader: attachmentLoader,
                                onFullscreenImage: onFullscreenImage,
                                draftValues: $draftValues,
                                onAction: onAction,
                                onAppAction: onAppAction
                            )
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            case "text":
                Text(node.text ?? "")
                    .font(.body)
                    .multilineTextAlignment(.leading)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            case "markdown":
                StructuredUIMarkdownNodeView(node: node)
            case "divider":
                Rectangle()
                    .fill(Palette.UI.divider.color)
                    .frame(height: 1)
                    .padding(.vertical, 2)
            case "button":
                Button {
                    if let appAction = node.action, onAppAction != nil {
                        let resolved = Self.resolveAppAction(
                            appAction,
                            isSubmit: node.isSubmitButton,
                            draftValues: draftValues
                        )
                        onAppAction?(resolved, node)
                        return
                    }
                    guard let actionId = node.actionId,
                        !isSending else { return }
                    if node.isSubmitButton {
                        onAction(actionId, node.id, draftValues)
                    } else {
                        onAction(actionId, node.id, nil)
                    }
                } label: {
                    StructuredUIButtonLabel(title: node.label ?? "")
                        .foregroundStyle(Palette.Text.contrast.color)
                        .padding(.vertical, 14)
                        .frame(maxWidth: .infinity)
                        .background(
                            RoundedRectangle(
                                cornerRadius: 12,
                                style: .continuous
                            )
                            .fill(Self.buttonFill(for: node))
                        )
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)
                .accessibilityLabel(node.label ?? "Button")
            case "list_row":
                StructuredUIListRowNodeView(
                    node: node,
                    isSending: isSending,
                    onAction: onAction
                ) { action, source in
                    let resolved = Self.resolveAppAction(
                        action,
                        isSubmit: false,
                        draftValues: draftValues
                    )
                    onAppAction?(resolved, source)
                }
            case "confirm":
                StructuredUIConfirmNodeView(
                    node: node,
                    isSending: isSending,
                    onAction: onAction
                )
            default:
                EmptyView()
            }
    }
}

private extension StructuredUINodeView {
    @ViewBuilder var controlNode: some View {
        switch node.type {
            case "checkbox":
                Button {
                    let next = !(draftValues[node.id]?.boolValue ?? false)
                    draftValues[node.id] = .bool(next)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: (draftValues[node.id]?.boolValue
                            ?? false) ? "checkmark.square.fill" : "square")
                            .foregroundStyle(
                                (draftValues[node.id]?.boolValue ?? false)
                                    ? Color.accentColor : Color.secondary
                            )
                        Text(node.label ?? node.id)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .foregroundStyle(
                                (draftValues[node.id]?.boolValue ?? false)
                                    && !isInteractive
                                    ? Color.accentColor
                                    : Color.primary
                            )
                    }
                    .padding(.vertical, 4)
                    .padding(.horizontal, 6)
                    .background(
                        (draftValues[node.id]?.boolValue ?? false)
                            && !isInteractive
                            ? Color.accentColor.opacity(0.12)
                            : Color.clear
                    )
                    .clipShape(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(node.label ?? node.id)
                .accessibilityAddTraits(
                    (draftValues[node.id]?.boolValue ?? false)
                        ? .isSelected : []
                )
            case "radio_group":
                VStack(alignment: .leading, spacing: 6) {
                    if let label = node.label, !label.isEmpty {
                        Text(label)
                            .font(.subheadline.weight(.semibold))
                    }
                    ForEach(node.options ?? [], id: \.id) { option in
                        let selected = radioSelected(node.id, option.id)
                        Button {
                            draftValues[node.id] = .string(option.id)
                        } label: {
                            HStack(spacing: 10) {
                                Image(
                                    systemName: selected
                                        ? "largecircle.fill.circle" : "circle"
                                )
                                    .foregroundStyle(
                                        selected ? Color.accentColor
                                            : Color.secondary
                                    )
                                Text(option.label)
                                    .frame(
                                        maxWidth: .infinity,
                                        alignment: .leading
                                    )
                                    .foregroundStyle(
                                        selected && !isInteractive ? Color
                                            .accentColor : Color.primary
                                    )
                            }
                            .padding(.vertical, 4)
                            .padding(.horizontal, 6)
                            .background(
                                selected && !isInteractive ? Color
                                    .accentColor.opacity(0.12) : Color.clear
                            )
                            .clipShape(
                                RoundedRectangle(
                                    cornerRadius: 8,
                                    style: .continuous
                                )
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(option.label)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
            case "select":
                VStack(alignment: .leading, spacing: 6) {
                    if let label = node.label, !label.isEmpty {
                        Text(label)
                            .font(.subheadline.weight(.semibold))
                    }
                    if node.multi == true {
                        ForEach(node.options ?? [], id: \.id) { option in
                            let selected = draftValues[node.id]?.stringListValue
                                .contains(option.id) ?? false
                            Button {
                                let isOn = !selected
                                var list = draftValues[node.id]?
                                    .stringListValue ?? []
                                if isOn {
                                    if !list.contains(
                                        option.id
                                    ) { list.append(option.id) }
                                } else {
                                    list.removeAll { $0 == option.id }
                                }
                                draftValues[node.id] = .strings(list)
                            } label: {
                                HStack(spacing: 10) {
                                    Image(
                                        systemName: selected
                                            ? "checkmark.square.fill" : "square"
                                    )
                                        .foregroundStyle(
                                            selected ? Color.accentColor
                                                : Color.secondary
                                        )
                                    Text(option.label)
                                        .frame(
                                            maxWidth: .infinity,
                                            alignment: .leading
                                        )
                                        .foregroundStyle(
                                            selected && !isInteractive ? Color
                                                .accentColor : Color.primary
                                        )
                                }
                                .padding(.vertical, 4)
                                .padding(.horizontal, 6)
                                .background(
                                    selected && !isInteractive ? Color
                                        .accentColor.opacity(0.12) : Color.clear
                                )
                                .clipShape(
                                    RoundedRectangle(
                                        cornerRadius: 8,
                                        style: .continuous
                                    )
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    } else if isInteractive {
                        Picker(
                            node.label ?? node.id,
                            selection: singleSelectBinding(for: node)
                        ) {
                            ForEach(node.options ?? [], id: \.id) { option in
                                Text(option.label).tag(option.id)
                            }
                        }
                        .pickerStyle(.menu)
                    } else {
                        let selectedId = draftValues[node.id]?.stringValue
                            ?? node.options?.first?.id
                        let selectedLabel = node.options?
                            .first { $0.id == selectedId }?.label
                            ?? selectedId
                            ?? ""
                        Text(selectedLabel)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 6)
                            .padding(.horizontal, 8)
                            .background(Color.accentColor.opacity(0.12))
                            .clipShape(
                                RoundedRectangle(
                                    cornerRadius: 8,
                                    style: .continuous
                                )
                            )
                    }
                }
            case "text_field":
                VStack(alignment: .leading, spacing: 4) {
                    if let label = node.label, !label.isEmpty {
                        Text(label)
                            .font(.subheadline.weight(.semibold))
                    }
                    if isInteractive {
                        TextField(
                            node.placeholder ?? "",
                            text: textFieldBinding(for: node)
                        )
                            .textFieldStyle(.roundedBorder)
                    } else {
                        Text(draftValues[node.id]?.stringValue.isEmpty == false
                             ? (draftValues[node.id]?.stringValue ?? "")
                             : (node.placeholder ?? "—"))
                            .foregroundStyle(
                                draftValues[node.id]?.stringValue
                                    .isEmpty == false
                                    ? Color.primary
                                    : Color.secondary
                            )
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 8)
                            .padding(.horizontal, 10)
                            .background(Color.accentColor.opacity(0.12))
                            .clipShape(
                                RoundedRectangle(
                                    cornerRadius: 8,
                                    style: .continuous
                                )
                            )
                    }
                }
            case "image":
                StructuredUIImageNodeView(
                    node: node,
                    loader: attachmentLoader,
                    onFullscreen: onFullscreenImage
                )
            case "link":
                StructuredUILinkNodeView(node: node)
            case "file":
                StructuredUIFileNodeView(node: node, loader: attachmentLoader)
            case "callout":
                StructuredUICalloutNodeView(node: node)
            case "spacer":
                StructuredUISpacerNodeView(node: node)
            case "progress":
                StructuredUIProgressNodeView(node: node)
            case "date":
                StructuredUIDateNodeView(
                    node: node,
                    draftValues: $draftValues,
                    isInteractive: isInteractive
                )
            case "time":
                StructuredUITimeNodeView(
                    node: node,
                    draftValues: $draftValues,
                    isInteractive: isInteractive
                )
            case "slider":
                StructuredUISliderNodeView(
                    node: node,
                    draftValues: $draftValues,
                    isInteractive: isInteractive
                )
            case "stepper":
                StructuredUIStepperNodeView(
                    node: node,
                    draftValues: $draftValues,
                    isInteractive: isInteractive
                )
            case "metric":
                StructuredUIMetricNodeView(node: node, onAppAction: onAppAction)
            case "table":
                StructuredUITableNodeView(node: node)
            case "chart":
                StructuredUIChartNodeView(node: node, onAppAction: onAppAction)
            case "timer":
                StructuredUITimerNodeView(node: node)
            default:
                EmptyView()
            }
    }
}
