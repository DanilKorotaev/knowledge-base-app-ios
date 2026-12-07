import SwiftUI
import UIKit

/// Ingress / automation card (`Screen / Chat — Ingress …`).
struct ExternalMessageBubbleView: View {
    let message: KBMessage
    @State private var isExpanded = false

    private var participantLabel: String {
        message.external?.participant?.label
            ?? message.external?.source
            ?? L10n.string("chat.external_participant")
    }

    private var summary: String {
        message.externalSummary
    }

    private var detail: String? {
        let text = message.external?.detail?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let text, !text.isEmpty else { return nil }
        return text
    }

    private var links: [KBExternalLink] {
        message.external?.links ?? []
    }

    private var hasDetails: Bool {
        detail != nil || !links.isEmpty
    }

    private var avatarURL: URL? {
        guard let raw = message.external?.participant?.avatarURL?
            .trimmingCharacters(in: .whitespacesAndNewlines),
            !raw.isEmpty
        else { return nil }
        if raw.hasPrefix("http://") || raw.hasPrefix("https://") {
            return URL(string: raw)
        }
        guard let base = AppConfiguration
            .url(for: AppConfiguration.Keys.apiBaseURL) else {
            return URL(string: raw)
        }
        var trimmed = raw
        if trimmed.hasPrefix("/") {
            trimmed.removeFirst()
        }
        return base.appendingPathComponent(trimmed)
    }

    private var eventTimeText: String? {
        guard let createdAt = message.createdAt else { return nil }
        return MessageTimestampFormatting.label(for: createdAt)
    }

    private var initials: String {
        let parts = participantLabel
            .split(whereSeparator: \.isWhitespace)
            .prefix(2)
        let chars = parts.compactMap(\.first)
        if !chars.isEmpty {
            return String(chars).uppercased()
        }
        return String(participantLabel.prefix(2)).uppercased()
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            avatar
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(participantLabel)
                        .font(.caption)
                        .foregroundStyle(Palette.Text.secondary.color)
                    Spacer(minLength: 0)
                    if let eventTimeText {
                        Text(eventTimeText)
                            .font(.caption2)
                            .foregroundStyle(Palette.Text.hint.color)
                            .accessibilityIdentifier(
                                "chat.message.external.time.\(message.id)"
                            )
                    }
                }
                Text(summary)
                    .font(.body.weight(.medium))
                    .foregroundStyle(Palette.Text.primary.color)
                    .fixedSize(horizontal: false, vertical: true)

                if hasDetails {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            isExpanded.toggle()
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(
                                systemName: isExpanded
                                    ? "chevron.up" : "chevron.down"
                            )
                            .font(.caption.weight(.semibold))
                            Text(
                                isExpanded
                                    ? "chat.external_hide_details"
                                    : "chat.external_show_details"
                            )
                            .font(.caption.weight(.semibold))
                        }
                        .foregroundStyle(Palette.Text.link.color)
                    }
                    .buttonStyle(.plain)
                }

                if isExpanded {
                    if let detail {
                        Text(detail)
                            .font(.subheadline)
                            .foregroundStyle(Palette.Text.secondary.color)
                            .textSelection(.enabled)
                    }
                    ForEach(links) { link in
                        if let url = URL(string: link.url) {
                            Link(link.title ?? link.url, destination: url)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Palette.Text.link.color)
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(Palette.Background.surface.color)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("chat.message.external.\(message.id)")
    }

    @ViewBuilder private var avatar: some View {
        Group {
            if let avatarURL {
                CachedRemoteImage(url: avatarURL)
            } else if message.external?.participant?.label != nil {
                Text(initials)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Palette.Text.contrast.color)
                    .frame(width: 32, height: 32)
                    .background(Palette.UI.accent.color)
                    .clipShape(Circle())
            } else {
                Image(systemName: "antenna.radiowaves.left.and.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Palette.Text.secondary.color)
                    .frame(width: 32, height: 32)
                    .background(Palette.Background.elevated.color)
                    .clipShape(Circle())
            }
        }
    }
}

/// Simple disk+memory avatar cache for ingress participant icons.
struct CachedRemoteImage: View {
    let url: URL
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                ProgressView()
            }
        }
        .frame(width: 32, height: 32)
        .clipShape(Circle())
        .task(id: url) {
            image = await IngressAvatarCache.shared.image(for: url)
        }
    }
}

actor IngressAvatarCache {
    static let shared = IngressAvatarCache()

    private var memory: [URL: UIImage] = [:]

    func image(for url: URL) async -> UIImage? {
        if let cached = memory[url] {
            return cached
        }
        let fileURL = cacheFileURL(for: url)
        if let data = try? Data(contentsOf: fileURL),
            let image = UIImage(data: data) {
            memory[url] = image
            return image
        }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            guard let image = UIImage(data: data) else { return nil }
            memory[url] = image
            try? FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try? data.write(to: fileURL, options: .atomic)
            return image
        } catch {
            return nil
        }
    }

    private func cacheFileURL(for url: URL) -> URL {
        let caches = FileManager.default.urls(
            for: .cachesDirectory,
            in: .userDomainMask
        ).first
        let base = caches ?? URL(
            fileURLWithPath: NSTemporaryDirectory(),
            isDirectory: true
        )
        let dir = base.appendingPathComponent(
            "ingress-avatars",
            isDirectory: true
        )
        let name = String(url.absoluteString.hashValue)
        return dir.appendingPathComponent(name)
    }
}
