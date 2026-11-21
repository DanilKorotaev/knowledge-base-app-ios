import Foundation

enum MarkdownListMarker: Equatable {
    case bullet
    case numbered(Int)
}

struct MarkdownListItem: Equatable {
    let indentLevel: Int
    let marker: MarkdownListMarker
    let text: String
}

enum MarkdownSegment: Equatable, Identifiable {
    case blank
    case horizontalRule
    case header(level: Int, line: String)
    case paragraph(String)
    case list([MarkdownListItem])
    case codeBlock(language: String?, code: String)
    case blockquote([String])

    var id: String {
        switch self {
        case .blank: return "blank"
        case .horizontalRule: return "hr"
        case let .header(level, line): return "h\(level)-\(line.hashValue)"
        case .paragraph(let line): return "p-\(line.hashValue)"
        case .list(let items):
            return "list-\(items.count)-\(items.first?.text.hashValue ?? 0)"
        case let .codeBlock(lang, code):
            return "code-\(lang ?? "")-\(code.hashValue)"
        case .blockquote(let lines): return "bq-\(lines.joined().hashValue)"
        }
    }
}

enum MarkdownLineParser {
    private static let thematicBreakCharacters: Set<Character> = [
        "-", "−", "–", "—", "*", "_"
    ]

    /// GFM thematic break: `---`, `***`, `___` (spaces allowed between chars).
    static func isThematicBreak(_ line: String) -> Bool {
        let compact = line
            .trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: " ", with: "")
        guard compact.count >= 3 else { return false }
        guard let marker = compact.first, thematicBreakCharacters
            .contains(marker) else { return false }
        return compact.allSatisfy { $0 == marker }
    }

    static func isCodeFenceOpening(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        return trimmed.hasPrefix("```") && trimmed.count >= 3
    }

    static func isCodeFenceClosing(_ line: String) -> Bool {
        line.trimmingCharacters(in: .whitespaces) == "```"
    }

    static func codeFenceLanguage(_ line: String) -> String? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard trimmed.hasPrefix("```") else { return nil }
        let lang = String(trimmed.dropFirst(3))
            .trimmingCharacters(in: .whitespaces)
        return lang.isEmpty ? nil : lang
    }

    static func parseListItem(_ line: String) -> MarkdownListItem? {
        let leading = line.prefix { $0 == " " }.count
        let indentLevel = leading / 2
        let trimmed = line.trimmingCharacters(in: .whitespaces)

        if let bullet = parseBullet(trimmed) {
            return MarkdownListItem(
                indentLevel: indentLevel,
                marker: .bullet,
                text: bullet
            )
        }
        if let (num, text) = parseNumbered(trimmed) {
            return MarkdownListItem(
                indentLevel: indentLevel,
                marker: .numbered(num),
                text: text
            )
        }
        return nil
    }

    private static func parseBullet(_ trimmed: String) -> String? {
        guard trimmed.count >= 2 else { return nil }
        let chars = Array(trimmed)
        let marker = chars[0]
        guard marker == "-" || marker == "*" || marker == "+" else {
            return nil
        }
        guard chars[1] == " " else { return nil }
        let text = String(trimmed.dropFirst(2))
            .trimmingCharacters(in: .whitespaces)
        return text.isEmpty ? nil : text
    }

    private static func parseNumbered(_ trimmed: String) -> (Int, String)? {
        guard let dot = trimmed.firstIndex(of: ".") else { return nil }
        let numPart = trimmed[..<dot]
        guard let num = Int(numPart), num > 0 else { return nil }
        var after = String(trimmed[trimmed.index(after: dot)...])
        if after.first == " " { after.removeFirst() }
        let text = after.trimmingCharacters(in: .whitespaces)
        return text.isEmpty ? nil : (num, text)
    }

    static func isBlockquoteLine(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        return trimmed.hasPrefix(">")
    }

    static func blockquoteContent(_ line: String) -> String {
        var trimmed = line.trimmingCharacters(in: .whitespaces)
        guard trimmed.first == ">" else { return line }
        trimmed.removeFirst()
        if trimmed.first == " " { trimmed.removeFirst() }
        return trimmed
    }
}

enum MarkdownSegmentParser {
    static func segments(from text: String) -> [MarkdownSegment] {
        var builder = Builder(lines: normalizedLines(from: text))
        return builder.parse()
    }

    private struct Builder {
        let lines: [String]
        var result: [MarkdownSegment] = []
        var index = 0
        var paragraphLines: [String] = []
        var paragraphBuffer: [String] = []

        mutating func parse() -> [MarkdownSegment] {
            while index < lines.count {
                let raw = lines[index]
                if raw.trimmingCharacters(in: .whitespaces).isEmpty {
                    consumeBlankRun()
                    continue
                }
                if consumeStructuredLine(raw) {
                    continue
                }
                paragraphLines.append(raw)
                index += 1
            }
            flushParagraph()
            trimEdgeBlanks(&result)
            return result
        }

        private mutating func flushParagraph() {
            guard !paragraphLines.isEmpty else { return }
            let pending = paragraphLines
            paragraphLines.removeAll()
            for line in pending {
                if MarkdownLineParser.isThematicBreak(line) {
                    appendParagraphBuffer()
                    result.append(.horizontalRule)
                } else if line.trimmingCharacters(in: .whitespaces).isEmpty {
                    appendParagraphBuffer()
                    appendBlank()
                } else {
                    paragraphBuffer.append(line)
                }
            }
            appendParagraphBuffer()
        }

        private mutating func appendParagraphBuffer() {
            guard !paragraphBuffer.isEmpty else { return }
            let joined = paragraphBuffer.joined(separator: "\n")
            paragraphBuffer.removeAll()
            guard !joined.trimmingCharacters(in: .whitespacesAndNewlines)
                .isEmpty else { return }
            result.append(.paragraph(joined))
        }

        private mutating func appendBlank() {
            if case .blank = result.last { return }
            result.append(.blank)
        }

        private mutating func consumeStructuredLine(_ raw: String) -> Bool {
            if MarkdownLineParser.isCodeFenceOpening(raw) {
                flushParagraph()
                let language = MarkdownLineParser.codeFenceLanguage(raw)
                index += 1
                var codeLines: [String] = []
                while index < lines.count, !MarkdownLineParser
                    .isCodeFenceClosing(lines[index]) {
                    codeLines.append(lines[index])
                    index += 1
                }
                if index < lines.count { index += 1 }
                let code = codeLines.joined(separator: "\n")
                result.append(.codeBlock(language: language, code: code))
                return true
            }
            if let first = MarkdownLineParser.parseListItem(raw) {
                flushParagraph()
                var items = [first]
                index += 1
                while index < lines.count, let next = MarkdownLineParser
                    .parseListItem(lines[index]) {
                    items.append(next)
                    index += 1
                }
                result.append(.list(items))
                return true
            }
            if MarkdownLineParser.isBlockquoteLine(raw) {
                flushParagraph()
                var quoteLines: [String] = []
                while index < lines.count, MarkdownLineParser
                    .isBlockquoteLine(lines[index]) {
                    quoteLines.append(
                        MarkdownLineParser.blockquoteContent(lines[index])
                    )
                    index += 1
                }
                result.append(.blockquote(quoteLines))
                return true
            }
            if MarkdownLineParser.isThematicBreak(raw) {
                flushParagraph()
                result.append(.horizontalRule)
                index += 1
                return true
            }
            let hashCount = raw.prefix { $0 == "#" }.count
            if hashCount > 0, hashCount <= 6, raw.dropFirst(hashCount)
                .first == " " {
                flushParagraph()
                result.append(.header(level: hashCount, line: raw))
                index += 1
                return true
            }
            return false
        }

        private mutating func consumeBlankRun() {
            flushParagraph()
            var blankRun = 0
            while index < lines.count,
                  lines[index].trimmingCharacters(in: .whitespaces).isEmpty {
                blankRun += 1
                index += 1
            }
            guard blankRun > 0 else { return }
            let nextLine = index < lines.count ? lines[index] : nil
            let nextIsBlock = nextLine
                .map(MarkdownSegmentParser.isBlockStartLine) ?? false
            // A single blank before a block element is structural only (no extra gap).
            // Two or more blanks collapse to one visual spacer.
            if !nextIsBlock || blankRun >= 2 {
                appendBlank()
            }
        }
    }

    private static func normalizedLines(from text: String) -> [String] {
        text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: "\n")
    }

    private static func isBlockStartLine(_ line: String) -> Bool {
        if MarkdownLineParser.isCodeFenceOpening(line) { return true }
        if MarkdownLineParser.parseListItem(line) != nil { return true }
        if MarkdownLineParser.isBlockquoteLine(line) { return true }
        if MarkdownLineParser.isThematicBreak(line) { return true }
        let hashCount = line.prefix { $0 == "#" }.count
        if hashCount > 0, hashCount <= 6, line.dropFirst(hashCount)
            .first == " " { return true }
        return false
    }

    private static func trimEdgeBlanks(_ segments: inout [MarkdownSegment]) {
        while segments.first == .blank { segments.removeFirst() }
        while segments.last == .blank { segments.removeLast() }
    }
}
