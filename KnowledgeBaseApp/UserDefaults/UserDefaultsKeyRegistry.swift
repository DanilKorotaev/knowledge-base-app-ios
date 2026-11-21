import Foundation

enum UserDefaultsValueType: String, CaseIterable, Identifiable {
    case string = "String"
    case bool = "Bool"
    case integer = "Int"
    case double = "Double"
    case date = "Date"
    case data = "Data"
    case json = "JSON"
    case unknown = "Unknown"

    var id: String { rawValue }

    static var addableCases: [UserDefaultsValueType] {
        [.string, .bool, .integer, .double, .date, .json]
    }
}

enum UserDefaultsKeyCategory: String, CaseIterable, Identifiable {
    case config = "Config"
    case voice = "Voice"
    case sessions = "Sessions"
    case logs = "Logs"
    case loggerTags = "Logger Tags"
    case inspector = "Inspector"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .config: return L10n.string("ud.category.config")
        case .voice: return L10n.string("ud.category.voice")
        case .sessions: return L10n.string("ud.category.sessions")
        case .logs: return L10n.string("ud.category.logs")
        case .loggerTags: return L10n.string("ud.category.logger_tags")
        case .inspector: return L10n.string("ud.category.inspector")
        }
    }
}

struct KnownUserDefaultsKey: Identifiable, Hashable {
    let key: UserDefaultsKey
    let description: String
    let category: UserDefaultsKeyCategory
    let valueType: UserDefaultsValueType

    var id: String { key.rawValue }
}

struct KnownUserDefaultsPrefix: Hashable, Equatable {
    let prefix: UserDefaultsKeyPrefix
    let description: String
    let category: UserDefaultsKeyCategory
    let valueType: UserDefaultsValueType
}

enum UserDefaultsKeyRegistry {
    static let allKeys: [KnownUserDefaultsKey] = [
        .init(
            key: .apiBaseURL,
            description: "KB App API base URL (Settings screen)",
            category: .config,
            valueType: .string
        ),
        .init(
            key: .serverURLHistory,
            description: "Recent KB App API base URLs for login suggestions",
            category: .config,
            valueType: .json
        ),
        .init(
            key: .defaultVoiceSession,
            description: "Default voice target session + optional TTL (JSON)",
            category: .voice,
            valueType: .data
        ),
        .init(
            key: .pinnedSessionIds,
            description: "Pinned session ids for list ordering (JSON array)",
            category: .sessions,
            valueType: .data
        ),
        .init(
            key: .loggerDebugConsole,
            description: "Log to console (os_log)",
            category: .logs,
            valueType: .bool
        ),
        .init(
            key: .loggerCrashLogUpload,
            description: "Upload the crashed session log file on next launch",
            category: .logs,
            valueType: .bool
        ),
        .init(
            key: .loggerSettingsVersion,
            description: "One-shot logger default migration version",
            category: .logs,
            valueType: .integer
        ),
        .init(
            key: .loggerPendingCrashSessions,
            description: "Log session ids waiting to upload after a crash",
            category: .logs,
            valueType: .json
        ),
        .init(
            key: .loggerFileEnabled,
            description: "Log to file",
            category: .logs,
            valueType: .bool
        ),
        .init(
            key: .loggerCrashlyticsLogging,
            description: "Copy log lines to Crashlytics breadcrumbs",
            category: .logs,
            valueType: .bool
        ),
        .init(
            key: .loggerVerboseNetwork,
            description: "Verbose HTTP logs (cURL + body)",
            category: .logs,
            valueType: .bool
        ),
        .init(
            key: .loggerTruncateHTTPBodies,
            description: "Truncate large HTTP bodies in verbose logs",
            category: .logs,
            valueType: .bool
        ),
        .init(
            key: .loggerMaxHTTPBodyBytes,
            description: "Max HTTP body bytes kept when truncation is on",
            category: .logs,
            valueType: .integer
        ),
        .init(
            key: .loggerMaxLogFiles,
            description: "Max log files to keep on disk",
            category: .logs,
            valueType: .integer
        ),
        .init(
            key: .loggerSessionId,
            description: "Current log session UUID",
            category: .logs,
            valueType: .string
        ),
        .init(
            key: .debugShakeToSendLogs,
            description: "Shake device to attach current log file to open chat",
            category: .logs,
            valueType: .bool
        ),
        .init(
            key: .inspectorVerboseLogging,
            description: "Verbose UserDefaults service logging",
            category: .inspector,
            valueType: .bool
        ),
        .init(
            key: .inspectorIgnoredUpdateKeys,
            description: "Keys ignored on write (inspector only)",
            category: .inspector,
            valueType: .json
        )
    ]

    static let knownPrefixes: [KnownUserDefaultsPrefix] = [
        .init(
            prefix: .loggerTag,
            description: "Per-tag logger enable flag",
            category: .loggerTags,
            valueType: .bool
        )
    ]

    static func knownKey(for key: String) -> KnownUserDefaultsKey? {
        if let exact = allKeys.first(where: { $0.key.rawValue == key }) {
            return exact
        }
        if let prefix = knownPrefixes
            .first(where: { key.hasPrefix($0.prefix.rawValue) }) {
            return KnownUserDefaultsKey(
                key: UserDefaultsKey(key),
                description: prefix.description,
                category: prefix.category,
                valueType: prefix.valueType
            )
        }
        return nil
    }
}
