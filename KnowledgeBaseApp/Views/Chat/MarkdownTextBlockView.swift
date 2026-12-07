import SwiftUI

/// Renders markdown text blocks: lists, code, quotes, headers, preserved line breaks.
struct MarkdownTextBlockView: View {
    let text: String
    var chrome: ChatBubbleChrome = .incoming

    private var segments: [MarkdownSegment] {
        MarkdownSegmentParser.segments(from: text)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                segmentView(segment)
            }
        }
        .textSelection(.enabled)
        .foregroundStyle(chrome.primaryText)
    }

    @ViewBuilder
    private func segmentView(_ segment: MarkdownSegment) -> some View {
        switch segment {
        case .blank:
            Color.clear.frame(height: 6)
        case .horizontalRule:
            Rectangle()
                .fill(chrome.divider)
                .frame(height: 1)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
        case let .header(level, line):
            Text(chrome.recolor(MessageContentRenderer.parseMarkdown(line)))
                .font(headerFont(level))
                .fontWeight(.semibold)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        case .paragraph(let line):
            Text(
                chrome.recolor(
                    MessageContentRenderer.inlineAttributedText(line)
                )
            )
            .font(.body)
            .lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        case .list(let items):
            listView(items)
        case let .codeBlock(language, code):
            MarkdownCodeBlockView(
                language: language,
                code: code,
                chrome: chrome
            )
        case .blockquote(let lines):
            blockquoteView(lines)
        }
    }

    @ViewBuilder
    private func listView(_ items: [MarkdownListItem]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                HStack(alignment: .top, spacing: 8) {
                    Text(listMarkerLabel(item.marker))
                        .font(.body)
                        .foregroundStyle(chrome.secondaryText)
                        .frame(width: 22, alignment: .trailing)
                    Text(
                        chrome.recolor(
                            MessageContentRenderer.inlineAttributedText(
                                item.text
                            )
                        )
                    )
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.leading, CGFloat(item.indentLevel) * 16)
            }
        }
    }

    @ViewBuilder
    private func blockquoteView(_ lines: [String]) -> some View {
        HStack(alignment: .top, spacing: 0) {
            Rectangle()
                .fill(chrome.quoteBar)
                .frame(width: 3)
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    Text(
                        chrome.recolor(
                            MessageContentRenderer.inlineAttributedText(line)
                        )
                    )
                    .font(.body)
                    .foregroundStyle(chrome.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.leading, 10)
            .padding(.vertical, 10)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(chrome.chipBackground)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func listMarkerLabel(_ marker: MarkdownListMarker) -> String {
        switch marker {
        case .bullet: return "•"
        case .numbered(let number): return "\(number)."
        }
    }

    private func headerFont(_ level: Int) -> Font {
        switch level {
        case 1: return .title2
        case 2: return .title3
        case 3: return .headline
        default: return .subheadline
        }
    }
}

/// Plain text with preserved line breaks.
struct PlainTextBlockView: View {
    let text: String
    var chrome: ChatBubbleChrome = .incoming

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(
                Array(text.components(separatedBy: "\n").enumerated()),
                id: \.offset
            ) { _, line in
                if line.trimmingCharacters(in: .whitespaces).isEmpty {
                    Color.clear.frame(height: 4)
                } else if MarkdownLineParser.isThematicBreak(line) {
                    Rectangle()
                        .fill(chrome.divider)
                        .frame(height: 1)
                        .padding(.vertical, 6)
                        .frame(maxWidth: .infinity)
                } else {
                    Text(line)
                        .font(.body)
                        .foregroundStyle(chrome.primaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .textSelection(.enabled)
    }
}
