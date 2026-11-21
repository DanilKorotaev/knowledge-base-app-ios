@testable import KnowledgeBaseApp
import XCTest

final class MessageContentRendererTests: XCTestCase {
    func testMarkdownBold() {
        let message = KBMessage(
            id: "1",
            role: .assistant,
            content: "**bold** text",
            createdAt: nil,
            contentFormat: .markdown
        )
        let attr = MessageContentRenderer.attributedText(for: message)
        XCTAssertFalse(String(attr.characters).isEmpty)
    }

    func testStripsTerminalEscapeSequences() {
        let content = "Done.\n\u{1B}[?25h"
        let attr = MessageContentRenderer
            .attributedText(from: content, format: .markdown)
        XCTAssertEqual(String(attr.characters), "Done.")
        XCTAssertFalse(String(attr.characters).contains("[?25h"))
    }

    func testMarkdownHeaderUsesFullSyntax() {
        let content = "### Блоки\n\n**жирный**"
        let attr = MessageContentRenderer.parseMarkdown(content)
        let plain = String(attr.characters)
        XCTAssertFalse(plain.contains("###"), "Header "
            + "markers should be parsed, not shown literally")
        XCTAssertTrue(plain.contains("Блоки"))
        XCTAssertTrue(plain.contains("жирный"))
    }

    func testFallbackHTMLToMarkdownWhenMislabeled() {
        let markdown = """
        ## Сценарий
        **6. Чтение** — append слился в один `<ul>`
        - 🎤 с голоса: «добавь лимоны»
        """
        let htmlRendered = MessageContentRenderer
            .attributedText(from: markdown, format: .html)
        XCTAssertTrue(
            MessageContentRenderer
                .shouldFallbackHTMLToMarkdown(
                    source: markdown,
                    htmlRendered: htmlRendered
                )
        )
        XCTAssertTrue(MessageContentRenderer.looksLikeMarkdown(markdown))
    }

    func testHTMLAttributedStripsForcedBlackForeground() {
        let html = #"<p style="color:#000000">Visible on dark</p>"#
        let attr = MessageContentRenderer
            .attributedText(from: html, format: .html)
        var sawForcedBlack = false
        for run in attr.runs {
            if let color = run.foregroundColor {
                // After strip, SwiftUI may still synthesize a semantic color — just ensure we
                // did not keep an opaque near-black from WebKit document styling.
                let resolved = UIColor(color)
                var red: CGFloat = 0
                var green: CGFloat = 0
                var blue: CGFloat = 0
                var alpha: CGFloat = 0
                resolved.getRed(
                    &red,
                    green: &green,
                    blue: &blue,
                    alpha: &alpha
                )
                if alpha > 0.9, red < 0.08, green < 0.08, blue < 0.08 {
                    sawForcedBlack = true
                }
            }
        }
        XCTAssertFalse(sawForcedBlack)
        XCTAssertTrue(String(attr.characters).contains("Visible on dark"))
    }

    func testMarkdownThematicBreak() {
        XCTAssertTrue(MarkdownLineParser.isThematicBreak("---"))
        XCTAssertTrue(MarkdownLineParser.isThematicBreak("- - -"))
        XCTAssertTrue(MarkdownLineParser.isThematicBreak("***"))
        XCTAssertTrue(MarkdownLineParser.isThematicBreak("___"))
        XCTAssertFalse(MarkdownLineParser.isThematicBreak("--"))
        XCTAssertFalse(MarkdownLineParser.isThematicBreak("--- still text"))
    }

    func testMarkdownSegmentParserThematicBreak() {
        let segments = MarkdownSegmentParser
            .segments(from: "Before\n\n---\n\nAfter")
        XCTAssertTrue(
            segments.contains {
                if case .horizontalRule = $0 { return true }; return false
            }
        )
        XCTAssertFalse(segments.contains { segment in
            if case .paragraph(let text) = segment { return text == "---" }
            return false
        })

        let unicodeDash = "Before\n\n−−−\n\nAfter"
        let unicodeSegments = MarkdownSegmentParser.segments(from: unicodeDash)
        XCTAssertTrue(
            unicodeSegments.contains {
                if case .horizontalRule = $0 { return true }; return false
            }
        )
    }

    func testMarkdownSegmentParserThematicBreakInsideParagraphBuffer() {
        let segments = MarkdownSegmentParser
            .segments(from: "Line one\n---\nLine two")
        XCTAssertEqual(
            segments.filter {
                if case .horizontalRule = $0 { return true }
                return false
            }.count,
            1
        )
    }

    func testMarkdownSegmentParserParagraphGrouping() {
        let md = """
        Line one
        Line two

        - first
        """
        let segments = MarkdownSegmentParser.segments(from: md)
        XCTAssertEqual(segments.count, 2)
        if case .paragraph(let text) = segments[0] {
            XCTAssertTrue(text.contains("Line one"))
            XCTAssertTrue(text.contains("Line two"))
        } else {
            XCTFail("expected merged paragraph")
        }
        if case .list(let items) = segments[1] {
            XCTAssertEqual(items.count, 1)
            XCTAssertEqual(items[0].text, "first")
        } else {
            XCTFail("expected list")
        }
    }

    func testMarkdownSegmentParserCollapsesRepeatedBlanks() {
        let md = "Intro\n\n\n\n- item"
        let segments = MarkdownSegmentParser.segments(from: md)
        let blankCount = segments.filter {
            if case .blank = $0 { return true }
            return false
        }.count
        XCTAssertEqual(blankCount, 1)
    }

    func testSingleBlankBeforeBlockOmitsBlankSegment() {
        let cases: [(String, (MarkdownSegment) -> Bool)] = [
            ("Intro\n\n- "
                + "item", { if case .list = $0 { return true }; return false }),
            ("Intro\n\n```\ncode\n```", {
                if case .codeBlock = $0 { return true }; return false
            }),
            ("Intro\n\n> quote", {
                if case .blockquote = $0 { return true }; return false
            }),
            ("Intro\n\n# Title", {
                if case .header = $0 { return true }; return false
            }),
            ("Intro\n\n---", {
                if case .horizontalRule = $0 { return true }; return false
            })
        ]
        for (md, matchesBlock) in cases {
            let segments = MarkdownSegmentParser.segments(from: md)
            XCTAssertFalse(
                segments.contains {
                    if case .blank = $0 { return true }; return false
                },
                "unexpected blank before block for: \(md.prefix(40))"
            )
            XCTAssertTrue(segments.contains(where: matchesBlock), "expected "
                + "block segment for: \(md.prefix(40))")
        }
    }

    func testMarkdownSegmentParserSingleBlankBetweenParagraphsKeepsBlank() {
        let md = "First\n\nSecond"
        let segments = MarkdownSegmentParser.segments(from: md)
        XCTAssertTrue(segments.contains {
            if case .blank = $0 { return true }; return false
        })
        XCTAssertEqual(
            segments.filter {
                if case .paragraph = $0 { return true }
                return false
            }.count,
            2
        )
    }

    func testMarkdownLineParserCodeFenceAndBlockquoteHelpers() {
        XCTAssertTrue(MarkdownLineParser.isCodeFenceOpening("```swift"))
        XCTAssertTrue(MarkdownLineParser.isCodeFenceClosing("```"))
        XCTAssertEqual(
            MarkdownLineParser.codeFenceLanguage("```python"),
            "python"
        )
        XCTAssertNil(MarkdownLineParser.codeFenceLanguage("``"))
        XCTAssertTrue(MarkdownLineParser.isBlockquoteLine("> quoted"))
        XCTAssertEqual(MarkdownLineParser.blockquoteContent("> hello"), "hello")
    }
}

extension MessageContentRendererTests {
    func testMarkdownLineParserListItemVariants() {
        XCTAssertEqual(MarkdownLineParser.parseListItem("1. "
            + "numbered")?.text, "numbered")
        XCTAssertEqual(MarkdownLineParser.parseListItem("+ "
            + "plus item")?.text, "plus item")
        XCTAssertNil(MarkdownLineParser.parseListItem("-"))
        XCTAssertNil(MarkdownLineParser.parseListItem("not a list"))
        if let nested = MarkdownLineParser.parseListItem("  - nested") {
            XCTAssertEqual(nested.indentLevel, 1)
            XCTAssertEqual(nested.text, "nested")
        } else {
            XCTFail("expected nested bullet")
        }
    }

    func testMarkdownSegmentParserNormalizesCarriageReturns() {
        let segments = MarkdownSegmentParser.segments(from: "One\r\nTwo\r")
        XCTAssertTrue(segments.contains { segment in
            if case .paragraph(let text) = segment {
                return text.contains("One") && text.contains("Two")
            }
            return false
        })
    }

    func testMarkdownSegmentParserNumberedListSegment() {
        let segments = MarkdownSegmentParser.segments(from: "1. one\n2. two")
        guard case .list(let items)? = segments.first else {
            return XCTFail("expected list")
        }
        XCTAssertEqual(items.count, 2)
        if case .numbered(1) = items[0]
            .marker { } else { XCTFail("expected numbered marker") }
    }

    func testMarkdownSegmentParserHeaderSegment() {
        let segments = MarkdownSegmentParser.segments(from: "## Subtitle")
        guard case .header(let level, let line)? = segments.first else {
            return XCTFail("expected header")
        }
        XCTAssertEqual(level, 2)
        XCTAssertEqual(line, "## Subtitle")
    }

    func testMarkdownSegmentParserMultilineBlockquote() {
        let segments = MarkdownSegmentParser.segments(from: "> one\n> two")
        guard case .blockquote(let lines)? = segments.first else {
            return XCTFail("expected blockquote")
        }
        XCTAssertEqual(lines, ["one", "two"])
    }

    func testMarkdownSegmentParserListAndCode() {
        let md = """
        Intro line

        - first
        - second

        ```swift
        let x = 1
        ```

        > quote one
        > quote two
        """
        let segments = MarkdownSegmentParser.segments(from: md)
        XCTAssertTrue(segments.contains { segment in
            if case .paragraph(let text)
                = segment { return text == "Intro line" }
            return false
        })
        XCTAssertTrue(segments.contains { segment in
            if case .list(let items) = segment {
                return items.count == 2 && items[0].text == "first"
            }
            return false
        })
        XCTAssertTrue(segments.contains {
            if case let .codeBlock(lang, code) = $0 {
                return lang == "swift" && code.contains("let x")
            }
            return false
        })
        XCTAssertTrue(segments.contains { segment in
            if case .blockquote(let lines)
                = segment { return lines == ["quote one", "quote two"] }
            return false
        })
    }

    func testMarkdownNestedListIndent() {
        let item = MarkdownLineParser.parseListItem("  - nested item")
        XCTAssertNotNil(item)
        XCTAssertEqual(item?.indentLevel, 1)
        XCTAssertEqual(item?.text, "nested item")
    }

    func testMarkdownTableParser() {
        let md = """
        Intro

        | A | B |
        |---|---|
        | 1 | 2 |

        Outro
        """
        let blocks = MarkdownBlockParser.blocks(from: md)
        XCTAssertEqual(blocks.count, 3)
        if case .text(let intro) = blocks[0] {
            XCTAssertTrue(intro.contains("Intro"))
        } else {
            XCTFail("expected text block")
        }
        if case let .table(header, rows) = blocks[1] {
            XCTAssertEqual(header, ["A", "B"])
            XCTAssertEqual(rows, [["1", "2"]])
            XCTAssertTrue(blocks[1].id.hasPrefix("tbl-"))
        } else {
            XCTFail("expected table block")
        }
    }

    func testMarkdownBlockParser_textBlockIdPrefix() {
        let blocks = MarkdownBlockParser.blocks(from: "Hello")
        XCTAssertEqual(blocks.count, 1)
        if case .text = blocks[0] {
            XCTAssertTrue(blocks[0].id.hasPrefix("t-"))
        } else {
            XCTFail("expected text block")
        }
    }

    func testHTMLFallbackToPlain() {
        let message = KBMessage(
            id: "1",
            role: .assistant,
            content: "<b>Hi</b>",
            createdAt: nil,
            contentFormat: .html
        )
        let attr = MessageContentRenderer.attributedText(for: message)
        XCTAssertTrue(String(attr.characters).contains("Hi"))
    }

    func testDocumentAttachments_excludesImagesAndVoice() {
        let message = KBMessage(
            id: "1",
            role: .user,
            content: "Files",
            createdAt: nil,
            attachments: [
                KBAttachment(
                    id: "1",
                    fileType: "photo",
                    fileName: "a.jpg",
                    fileSize: 10,
                    mimeType: "image/jpeg",
                    downloadURL: "/a",
                    transcription: nil
                ),
                KBAttachment(
                    id: "2",
                    fileType: "voice",
                    fileName: "v.m4a",
                    fileSize: 20,
                    mimeType: "audio/mp4",
                    downloadURL: "/v",
                    transcription: "hi"
                ),
                KBAttachment(
                    id: "3",
                    fileType: "document",
                    fileName: "notes.pdf",
                    fileSize: 30,
                    mimeType: "application/pdf",
                    downloadURL: "/d",
                    transcription: nil
                )
            ]
        )

        XCTAssertEqual(message.documentAttachments.count, 1)
        XCTAssertEqual(message.documentAttachments.first?.fileName, "notes.pdf")
    }
}
