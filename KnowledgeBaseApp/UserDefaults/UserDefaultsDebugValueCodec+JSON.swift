import Foundation

extension UserDefaultsDebugValueCodec {
    static func normalizedJSONValue(
        from value: Any,
        path: String,
        archivedValuePaths:
            inout [String: UserDefaultsInspectorArchivedValueStrategy]
    ) -> Any? {
        if let object = normalizedDictionary(
            from: value,
            path: path,
            archivedValuePaths: &archivedValuePaths
        ) {
            return object
        }
        switch value {
        case let array as [Any]:
            return array.enumerated().map { index, item in
                let nextPath = "\(path)[\(index)]"
                return normalizedJSONValue(
                    from: item,
                    path: nextPath,
                    archivedValuePaths: &archivedValuePaths
                )
                    ?? NSNull()
            }
        case let array as NSArray:
            return array.enumerated().map { index, item in
                let nextPath = "\(path)[\(index)]"
                return normalizedJSONValue(
                    from: item,
                    path: nextPath,
                    archivedValuePaths: &archivedValuePaths
                )
                    ?? NSNull()
            }
        case let data as Data:
            return normalizedJSONDataValue(
                from: data,
                path: path,
                archivedValuePaths: &archivedValuePaths
            )
        case let date as Date:
            return ISO8601DateFormatter().string(from: date)
        case let number as NSNumber where CFGetTypeID(
            number
        ) == CFBooleanGetTypeID():
            return number.boolValue
        case let number as NSNumber:
            return number
        case let string as NSString:
            return string as String
        case is NSNull:
            return NSNull()
        default:
            return String(describing: value)
        }
    }

    private static func normalizedDictionary(
        from value: Any,
        path: String,
        archivedValuePaths:
            inout [String: UserDefaultsInspectorArchivedValueStrategy]
    ) -> Any? {
        if let dictionary = value as? [String: Any] {
            var result: [String: Any] = [:]
            for (key, item) in dictionary {
                let nextPath = path.isEmpty ? key : "\(path).\(key)"
                result[key] = normalizedJSONValue(
                    from: item,
                    path: nextPath,
                    archivedValuePaths: &archivedValuePaths
                ) ?? NSNull()
            }
            return result
        }
        if let dictionary = value as? NSDictionary {
            var result: [String: Any] = [:]
            for case let key as NSString in dictionary.allKeys {
                let raw = dictionary[key] ?? NSNull()
                let keyString = key as String
                let nextPath = path.isEmpty ? keyString : "\(path).\(keyString)"
                result[keyString] = normalizedJSONValue(
                    from: raw,
                    path: nextPath,
                    archivedValuePaths: &archivedValuePaths
                ) ?? NSNull()
            }
            return result
        }
        return nil
    }

    private static func normalizedJSONDataValue(
        from data: Data,
        path: String,
        archivedValuePaths:
            inout [String: UserDefaultsInspectorArchivedValueStrategy]
    ) -> Any {
        if let archivedObject = decodedArchivedObject(from: data),
           !(archivedObject is NSData) {
            archivedValuePaths[path] = .keyedArchive
            return normalizedJSONValue(
                from: archivedObject,
                path: path,
                archivedValuePaths: &archivedValuePaths
            )
                ?? NSNull()
        }

        var format = PropertyListSerialization.PropertyListFormat.binary
        if let plistObject = try? PropertyListSerialization
            .propertyList(from: data, options: [], format: &format) {
            archivedValuePaths[path] = .plist
            return normalizedJSONValue(
                from: plistObject,
                path: path,
                archivedValuePaths: &archivedValuePaths
            )
                ?? NSNull()
        }

        if let jsonObject = try? JSONSerialization.jsonObject(with: data) {
            return normalizedJSONValue(
                from: jsonObject,
                path: path,
                archivedValuePaths: &archivedValuePaths
            )
                ?? NSNull()
        }

        if let utf8String = String(data: data, encoding: .utf8),
            utf8String.isEmpty == false {
            return utf8String
        }

        return ["__type": "Data", "base64": data.base64EncodedString()]
    }

    static func applyingArchivedValueStrategies(
        to jsonObject: Any,
        archivedValuePaths: [String: UserDefaultsInspectorArchivedValueStrategy]
    ) -> Any {
        guard archivedValuePaths.isEmpty == false else {
            return jsonObject
        }

        guard var root = jsonObject as? [String: Any] else {
            return jsonObject
        }

        for (path, strategy) in archivedValuePaths {
            guard let valueAtPath
                = value(in: root, path: path) else { continue }
            guard let encoded = encodedValue(
                for: valueAtPath,
                strategy: strategy
            ) else { continue }
            setValue(encoded, in: &root, path: path)
        }

        return root
    }

    private static func encodedValue(
        for value: Any,
        strategy: UserDefaultsInspectorArchivedValueStrategy
    ) -> Any? {
        switch strategy {
        case .keyedArchive:
            return try? NSKeyedArchiver
                .archivedData(
                    withRootObject: value,
                    requiringSecureCoding: false
                )
        case .plist:
            return try? PropertyListSerialization
                .data(fromPropertyList: value, format: .binary, options: 0)
        }
    }

    private static func value(in root: [String: Any], path: String) -> Any? {
        let parts = pathParts(path)
        var current: Any = root

        for part in parts {
            switch part {
            case .key(let key):
                if let dict = current as? [String: Any], let next = dict[key] {
                    current = next
                } else {
                    return nil
                }
            case .index(let index):
                if let array = current as? [Any],
                    array.indices.contains(index) {
                    current = array[index]
                } else {
                    return nil
                }
            }
        }
        return current
    }

    private static func setValue(
        _ newValue: Any,
        in root: inout [String: Any],
        path: String
    ) {
        let parts = pathParts(path)
        guard parts.isEmpty == false else {
            return
        }

        func set(_ container: inout Any, _ pathParts: ArraySlice<PathPart>) {
            guard let head = pathParts.first else {
                return
            }
            let tail = pathParts.dropFirst()

            switch head {
            case .key(let key):
                var dict = (container as? [String: Any]) ?? [:]
                if tail.isEmpty {
                    dict[key] = newValue
                    container = dict
                    return
                }
                var next: Any = dict[key] ?? [:]
                set(&next, tail)
                dict[key] = next
                container = dict
            case .index(let index):
                var array = (container as? [Any]) ?? []
                if array.indices.contains(index) == false {
                    array.append(
                        contentsOf: Array(
                            repeating: NSNull(), count:
                                max(0, index - array.count + 1)
                        )
                    )
                }
                if tail.isEmpty {
                    array[index] = newValue
                    container = array
                    return
                }
                var next: Any = array[index]
                set(&next, tail)
                array[index] = next
                container = array
            }
        }

        var container: Any = root
        set(&container, parts[...])
        root = (container as? [String: Any]) ?? root
    }

    private enum PathPart {
        case key(String)
        case index(Int)
    }

    private static func pathParts(_ path: String) -> [PathPart] {
        var result: [PathPart] = []
        var buffer = ""
        var i = path.startIndex

        func flushKeyIfNeeded() {
            if buffer.isEmpty == false {
                result.append(.key(buffer))
                buffer = ""
            }
        }

        while i < path.endIndex {
            let character = path[i]
            if character == "." {
                flushKeyIfNeeded()
                i = path.index(after: i)
                continue
            }
            if character == "[" {
                flushKeyIfNeeded()
                let close = path[i...].firstIndex(of: "]") ?? path.endIndex
                let numberStart = path.index(after: i)
                let numberString = String(path[numberStart..<close])
                if let index = Int(numberString) {
                    result.append(.index(index))
                }
                i = close < path.endIndex ? path.index(after: close) : close
                continue
            }
            buffer.append(character)
            i = path.index(after: i)
        }
        flushKeyIfNeeded()
        return result
    }

    private static func decodedArchivedObject(from data: Data) -> Any? {
        guard let unarchiver
            = try? NSKeyedUnarchiver(forReadingFrom: data) else {
            return nil
        }
        unarchiver.requiresSecureCoding = false
        let object = unarchiver
            .decodeObject(forKey: NSKeyedArchiveRootObjectKey)
        unarchiver.finishDecoding()
        return object
    }
}
