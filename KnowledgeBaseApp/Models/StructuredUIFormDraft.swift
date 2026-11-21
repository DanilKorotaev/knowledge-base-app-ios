import Foundation

enum StructuredUIFormDraft {
    private static let formFieldTypes: Set<String> = [
        "checkbox",
        "radio_group",
        "select",
        "text_field",
        "date",
        "time",
        "slider",
        "stepper"
    ]

    /// Seed local draft from server node tree (checkbox / radio / select / text_field).
    static func seed(from document: KBStructuredUIDocument)
        -> [String: StructuredUIFormValue] {
        var values: [String: StructuredUIFormValue] = [:]

        func walk(_ node: KBStructuredUINode) {
            switch node.type {
            case "checkbox":
                values[node.id] = node.value ?? .bool(false)
            case "radio_group", "text_field":
                seedChoiceField(node, into: &values)
            case "select":
                seedSelectField(node, into: &values)
            case "date", "time":
                values[node.id] = node.value ?? .string("")
            case "slider":
                values[node.id] = node.value ?? .number(node.minimum ?? 0)
            case "stepper":
                values[node.id] = node.value ?? .number(node.minimum ?? 0)
            default:
                break
            }
            for child in node.supportedChildren {
                walk(child)
            }
        }

        walk(document.screen)
        return values
    }

    private static func seedChoiceField(
        _ node: KBStructuredUINode,
        into values: inout [String: StructuredUIFormValue]
    ) {
        if let value = node.value {
            values[node.id] = value
        } else if node.type == "text_field" {
            values[node.id] = .string("")
        } else if let first = node.options?.first {
            values[node.id] = .string(first.id)
        }
    }

    private static func seedSelectField(
        _ node: KBStructuredUINode,
        into values: inout [String: StructuredUIFormValue]
    ) {
        if let value = node.value {
            values[node.id] = value
        } else if node.multi == true {
            values[node.id] = .strings([])
        } else if let first = node.options?.first {
            values[node.id] = .string(first.id)
        }
    }

    /// Bake submitted values into field nodes so history panels show the user's choices.
    static func applying(
        _ values: [String: StructuredUIFormValue],
        to document: KBStructuredUIDocument
    ) -> KBStructuredUIDocument {
        guard !values.isEmpty else { return document }
        return KBStructuredUIDocument(
            schemaVersion: document.schemaVersion,
            screen: mapNode(document.screen, values: values)
        )
    }

    private static func mapNode(
        _ node: KBStructuredUINode,
        values: [String: StructuredUIFormValue]
    ) -> KBStructuredUINode {
        let children = node.children?.map { mapNode($0, values: values) }
        let value: StructuredUIFormValue?
        if formFieldTypes.contains(node.type), let submitted = values[node.id] {
            value = submitted
        } else {
            value = node.value
        }
        return KBStructuredUINode(
            type: node.type,
            id: node.id,
            text: node.text,
            label: node.label,
            actionId: node.actionId,
            action: node.action,
            children: children,
            value: value,
            placeholder: node.placeholder,
            maxLength: node.maxLength,
            options: node.options,
            multi: node.multi,
            submit: node.submit,
            url: node.url,
            downloadURL: node.downloadURL,
            fileName: node.fileName,
            fileSize: node.fileSize,
            alt: node.alt,
            contentMode: node.contentMode,
            variant: node.variant,
            height: node.height,
            current: node.current,
            total: node.total,
            spacing: node.spacing,
            progressFraction: node.progressFraction,
            minimum: node.minimum,
            maximum: node.maximum,
            step: node.step,
            columns: node.columns,
            rows: node.rows,
            scrollHorizontal: node.scrollHorizontal,
            series: node.series,
            systemImage: node.systemImage,
            swipeActions: node.swipeActions
        )
    }

    static func summaryLine(from values: [String: StructuredUIFormValue])
        -> String {
        let parts = values.keys.sorted().compactMap { key -> String? in
            guard let value = values[key] else { return nil }
            switch value {
            case .bool(let flag):
                return "\(key)=\(flag ? "true" : "false")"
            case .string(let text):
                let trimmed = text
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { return nil }
                return "\(key)=\(trimmed)"
            case .strings(let list):
                guard !list.isEmpty else { return nil }
                return "\(key)=[\(list.joined(separator: ","))]"
            case .number(let number):
                if number.rounded() == number {
                    return "\(key)=\(Int(number.rounded()))"
                }
                return "\(key)=\(number)"
            }
        }
        guard !parts.isEmpty else { return "[UI] submit" }
        return "[UI] " + parts.joined(separator: "; ")
    }
}
