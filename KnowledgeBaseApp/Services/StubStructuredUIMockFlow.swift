import Foundation

enum StubStructuredUIMockFlow {
    struct Result {
        let screen: KBStructuredUIDocument
        let userContent: String?
        let assistantContent: String
    }

    static func apply(
        actionId: String,
        componentId: String,
        values: [String: StructuredUIFormValue]? = nil
    ) -> Result {
        _ = componentId
        switch actionId {
        case "start":
            return Result(
                screen: welcomeScreen(),
                userContent: nil,
                assistantContent: "Interactive UI ready."
            )
        case "confirm_yes":
            return Result(
                screen: confirmedScreen(),
                userContent: "[UI] Yes",
                assistantContent: "You selected Yes."
            )
        case "confirm_no":
            return Result(
                screen: declinedScreen(),
                userContent: "[UI] No",
                assistantContent: "You selected No."
            )
        case "open_form":
            return Result(
                screen: formScreen(),
                userContent: "[UI] Open form",
                assistantContent: "Fill the form, then submit."
            )
        case "submit_form":
            let summary = StructuredUIFormDraft.summaryLine(from: values ?? [:])
            return Result(
                screen: formSubmittedScreen(summary: summary),
                userContent: summary,
                assistantContent: "Form received."
            )
        case "done":
            return Result(
                screen: finishedScreen(),
                userContent: "[UI] Done",
                assistantContent: "Flow finished."
            )
        case "dismiss":
            return Result(
                screen: dismissedScreen(),
                userContent: nil,
                assistantContent: "Interactive UI closed."
            )
        default:
            fatalError("Unknown structured UI action: \(actionId)")
        }
    }

    private static func welcomeScreen() -> KBStructuredUIDocument {
        screenDocument(
            root: node(
                type: "vstack",
                id: "root",
                children: [
                    node(type: "text", id: "title", text: "Choose an action"),
                    node(type: "text", id: "subtitle", text: "Mock "
                        + "structured UI flow (MVP)."),
                    node(
                        type: "button",
                        id: "btn_yes",
                        label: "Yes",
                        actionId: "confirm_yes"
                    ),
                    node(
                        type: "button",
                        id: "btn_no",
                        label: "No",
                        actionId: "confirm_no"
                    ),
                    node(
                        type: "button",
                        id: "btn_form",
                        label: "Open form",
                        actionId: "open_form"
                    )
                ]
            )
        )
    }

    private static func formScreen() -> KBStructuredUIDocument {
        screenDocument(
            root: node(
                type: "vstack",
                id: "root",
                children: [
                    node(type: "text", id: "title", text: "Preferences"),
                    node(
                        type: "checkbox",
                        id: "notify",
                        label: "Notify me",
                        value: .bool(true)
                    ),
                    node(
                        type: "radio_group",
                        id: "theme",
                        label: "Theme",
                        value: .string("system"),
                        options: [
                            KBStructuredUIOption(id: "system", label: "System"),
                            KBStructuredUIOption(id: "light", label: "Light"),
                            KBStructuredUIOption(id: "dark", label: "Dark")
                        ]
                    ),
                    node(
                        type: "select",
                        id: "topics",
                        label: "Topics",
                        value: .strings(["ios"]),
                        options: [
                            KBStructuredUIOption(id: "ios", label: "iOS"),
                            KBStructuredUIOption(id: "bot", label: "Bot"),
                            KBStructuredUIOption(id: "infra", label: "Infra")
                        ],
                        multi: true
                    ),
                    node(
                        type: "text_field",
                        id: "note",
                        label: "Note",
                        value: .string(""),
                        placeholder: "Optional note",
                        maxLength: 120
                    ),
                    node(
                        type: "button",
                        id: "btn_submit",
                        label: "Submit",
                        actionId: "submit_form",
                        submit: true
                    )
                ]
            )
        )
    }

    private static func formSubmittedScreen(summary: String)
        -> KBStructuredUIDocument {
        screenDocument(
            root: node(
                type: "vstack",
                id: "root",
                children: [
                    node(type: "text", id: "title", text: "Submitted"),
                    node(type: "text", id: "body", text: summary),
                    node(
                        type: "button",
                        id: "btn_done",
                        label: "Done",
                        actionId: "done"
                    )
                ]
            )
        )
    }

    private static func confirmedScreen() -> KBStructuredUIDocument {
        screenDocument(
            root: node(
                type: "vstack",
                id: "root",
                children: [
                    node(type: "text", id: "title", text: "Confirmed"),
                    node(type: "text", id: "body", text: "You "
                        + "chose Yes. Tap Done to finish."),
                    node(
                        type: "button",
                        id: "btn_done",
                        label: "Done",
                        actionId: "done"
                    )
                ]
            )
        )
    }

    private static func declinedScreen() -> KBStructuredUIDocument {
        screenDocument(
            root: node(
                type: "vstack",
                id: "root",
                children: [
                    node(type: "text", id: "title", text: "Declined"),
                    node(type: "text", id: "body", text: "You "
                        + "chose No. Tap Done to finish."),
                    node(
                        type: "button",
                        id: "btn_done",
                        label: "Done",
                        actionId: "done"
                    )
                ]
            )
        )
    }

    private static func finishedScreen() -> KBStructuredUIDocument {
        screenDocument(
            root: node(
                type: "vstack",
                id: "root",
                children: [
                    node(type: "text", id: "title", text: "Finished"),
                    node(type: "text", id: "body", text: "Mock flow complete.")
                ]
            )
        )
    }

    private static func dismissedScreen() -> KBStructuredUIDocument {
        screenDocument(
            root: node(
                type: "vstack",
                id: "root",
                children: [
                    node(type: "text", id: "title", text: "Interactive UI off"),
                    node(type: "text", id: "body", text: "Mode "
                        + "turned off. You can continue in the chat.")
                ]
            )
        )
    }
}

extension StubStructuredUIMockFlow {
    private static func screenDocument(root: KBStructuredUINode)
        -> KBStructuredUIDocument {
        KBStructuredUIDocument(schemaVersion: 1, screen: root)
    }

    private static func node(
        type: String,
        id: String,
        text: String? = nil,
        label: String? = nil,
        actionId: String? = nil,
        children: [KBStructuredUINode]? = nil,
        value: StructuredUIFormValue? = nil,
        placeholder: String? = nil,
        maxLength: Int? = nil,
        options: [KBStructuredUIOption]? = nil,
        multi: Bool? = nil,
        submit: Bool? = nil
    ) -> KBStructuredUINode {
        KBStructuredUINode(
            type: type,
            id: id,
            text: text,
            label: label,
            actionId: actionId,
            children: children,
            value: value,
            placeholder: placeholder,
            maxLength: maxLength,
            options: options,
            multi: multi,
            submit: submit
        )
    }
}
