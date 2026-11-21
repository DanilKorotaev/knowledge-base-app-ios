//
//  UserDefaultsDebugValueCodec.swift
//  KnowledgeBaseApp
//
//  Created by danil.korotaev on 17.04.2026.
//  Copyright © 2026 allgoritm. All rights reserved.
//

import Foundation

enum UserDefaultsDebugValueCodec {
    static let displayDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .medium
        return formatter
    }()

    static func makeSnapshot(from rawValue: Any?)
        -> UserDefaultsInspectorValueSnapshot {
        let valueType = detectType(rawValue)
        let typeName = rawValue
            .map { String(describing: type(of: $0)) } ?? "nil"
        switch valueType {
        case .bool:
            let boolValue = rawValue as? Bool ?? false
            return snapshot(
                typeName: typeName,
                valueType: valueType,
                fields: SnapshotFields(
                    stringValue: "\(boolValue)",
                    boolValue: boolValue
                )
            )
        case .integer, .double:
            let text = rawValue.map { "\($0)" } ?? ""
            return snapshot(
                typeName: typeName,
                valueType: valueType,
                fields: SnapshotFields(stringValue: text)
            )
        case .string:
            return snapshot(
                typeName: typeName,
                valueType: valueType,
                fields: SnapshotFields(stringValue: rawValue as? String ?? "")
            )
        case .date:
            return snapshot(
                typeName: typeName,
                valueType: valueType,
                fields: SnapshotFields(dateValue: rawValue as? Date ?? Date())
            )
        case .data:
            return dataSnapshot(
                rawValue: rawValue,
                typeName: typeName,
                valueType: valueType
            )
        case .json:
            let normalized = prettyJSONWithMetadata(rawValue as Any)
            return snapshot(
                typeName: typeName,
                valueType: valueType,
                fields: SnapshotFields(
                    stringValue: normalized.pretty,
                    archivedValuePaths: normalized.archivedValuePaths
                )
            )
        case .unknown:
            let text = rawValue.map { String(describing: $0) } ?? ""
            return snapshot(
                typeName: typeName,
                valueType: valueType,
                fields: SnapshotFields(stringValue: text)
            )
        }
    }

    private struct SnapshotFields {
        var stringValue = ""
        var boolValue = false
        var dateValue = Date()
        var dataSize = ""
        var decodedDataAsJSON = false
        var archivedValuePaths:
            [String: UserDefaultsInspectorArchivedValueStrategy] = [:]
    }

    private static func snapshot(
        typeName: String,
        valueType: UserDefaultsValueType,
        fields: SnapshotFields
    ) -> UserDefaultsInspectorValueSnapshot {
        .init(
            typeName: typeName,
            valueType: valueType,
            stringValue: fields.stringValue,
            boolValue: fields.boolValue,
            dateValue: fields.dateValue,
            dataSize: fields.dataSize,
            decodedDataAsJSON: fields.decodedDataAsJSON,
            archivedValuePaths: fields.archivedValuePaths
        )
    }

    private static func dataSnapshot(
        rawValue: Any?,
        typeName: String,
        valueType: UserDefaultsValueType
    ) -> UserDefaultsInspectorValueSnapshot {
        if let data = rawValue as? Data,
           let jsonObject = try? JSONSerialization.jsonObject(with: data),
           JSONSerialization.isValidJSONObject(jsonObject) {
            let normalized = prettyJSONWithMetadata(jsonObject)
            return snapshot(
                typeName: typeName,
                valueType: valueType,
                fields: SnapshotFields(
                    stringValue: normalized.pretty,
                    decodedDataAsJSON: true,
                    archivedValuePaths: normalized.archivedValuePaths
                )
            )
        }
        let size = (rawValue as? Data).map { "\($0.count) bytes" } ?? "nil"
        return snapshot(
            typeName: typeName,
            valueType: valueType,
            fields: SnapshotFields(dataSize: size)
        )
    }

    static func makeStoredValue(for update: UserDefaultsInspectorUpdate) throws
        -> Any {
        switch update.valueType {
        case .bool:
            return update.boolValue
        case .integer:
            return try storedInteger(from: update)
        case .double:
            return try storedDouble(from: update)
        case .string:
            return update.stringValue
        case .date:
            return update.dateValue
        case .data:
            return try storedData(from: update)
        case .json:
            return try storedJSON(from: update)
        case .unknown:
            return update.stringValue
        }
    }

    private static func storedInteger(
        from update: UserDefaultsInspectorUpdate
    ) throws -> Int {
        guard let intVal = Int(update.stringValue) else {
            throw UserDefaultsInspectorServiceError.invalidNumber
        }
        return intVal
    }

    private static func storedDouble(
        from update: UserDefaultsInspectorUpdate
    ) throws -> Double {
        guard let doubleVal = Double(update.stringValue) else {
            throw UserDefaultsInspectorServiceError.invalidNumber
        }
        return doubleVal
    }

    private static func storedData(
        from update: UserDefaultsInspectorUpdate
    ) throws -> Data {
        guard update.decodedDataAsJSON else {
            throw UserDefaultsInspectorServiceError.dataNotEditable
        }
        guard let data = update.stringValue.data(using: .utf8),
              let jsonObject = try? JSONSerialization.jsonObject(with: data)
        else {
            throw UserDefaultsInspectorServiceError.invalidJSON
        }
        let transformed = applyingArchivedValueStrategies(
            to: jsonObject,
            archivedValuePaths: update.archivedValuePaths
        )
        guard let serialized = try? JSONSerialization
            .data(withJSONObject: transformed) else {
            throw UserDefaultsInspectorServiceError.invalidJSON
        }
        return serialized
    }

    private static func storedJSON(
        from update: UserDefaultsInspectorUpdate
    ) throws -> Any {
        guard let data = update.stringValue.data(using: .utf8),
              let jsonObject = try? JSONSerialization.jsonObject(with: data)
        else {
            throw UserDefaultsInspectorServiceError.invalidJSON
        }
        return applyingArchivedValueStrategies(
            to: jsonObject,
            archivedValuePaths: update.archivedValuePaths
        )
    }

    static func detectType(_ value: Any?) -> UserDefaultsValueType {
        guard let value else {
            return .unknown
        }
        if let number = value as? NSNumber,
            CFGetTypeID(number) == CFBooleanGetTypeID() {
            return .bool
        }
        switch value {
        case is Int: return .integer
        case is Double, is Float: return .double
        case is String: return .string
        case is Date: return .date
        case is Data: return .data
        case is [Any], is [String: Any], is NSArray, is NSDictionary:
            return .json
        default: return .unknown
        }
    }

    // MARK: - Normalize / Archive

    private struct PrettyJSONResult {
        let pretty: String
        let archivedValuePaths:
            [String: UserDefaultsInspectorArchivedValueStrategy]
    }

    private static func prettyJSONWithMetadata(_ value: Any)
        -> PrettyJSONResult {
        var archivedValuePaths:
            [String: UserDefaultsInspectorArchivedValueStrategy] = [:]
        guard let normalizedValue = normalizedJSONValue(
            from: value,
            path: "",
            archivedValuePaths: &archivedValuePaths
        ),
              JSONSerialization.isValidJSONObject(normalizedValue),
              let data = try? JSONSerialization.data(
                  withJSONObject: normalizedValue,
                  options: [.prettyPrinted, .sortedKeys]
              ),
              let string = String(data: data, encoding: .utf8)
        else {
            return PrettyJSONResult(
                pretty: String(describing: value),
                archivedValuePaths: [:]
            )
        }
        return PrettyJSONResult(
            pretty: string,
            archivedValuePaths: archivedValuePaths
        )
    }
}
