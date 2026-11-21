import Foundation
import UIKit
import UniformTypeIdentifiers

/// Materializes clipboard / drop image providers into composer `PendingAttachment`s (images only).
enum ClipboardMediaImporter {
    static var pasteboardHasImages: Bool {
        let board = UIPasteboard.general
        if board.hasImages { return true }
        return board.itemProviders.contains { providerHasImage($0) }
    }

    /// Loads image attachments from the general pasteboard (async provider load + sync fallbacks).
    static func loadAttachmentsFromPasteboard(
        maxCount: Int = ComposerAttachmentLimits.maxFileAttachments
    ) async -> [PendingAttachment] {
        guard maxCount > 0 else { return [] }

        let delaysNs: [UInt64]
            = [0, 120_000_000, 280_000_000, 550_000_000, 900_000_000]
        var lastAttempt = 1
        var usedFallback = false
        var source = "none"
        var result: [PendingAttachment] = []

        for (index, delay) in delaysNs.enumerated() {
            if delay > 0 {
                try? await Task.sleep(nanoseconds: delay)
            }
            lastAttempt = index + 1
            let board = UIPasteboard.general
            if index == 0 {
                ComposerPasteLogger.loadStarted(
                    maxCount: maxCount,
                    hasImages: pasteboardHasImages,
                    providerCount: board.itemProviders.count,
                    types: board.types.joined(separator: ",")
                )
            }

            result = await loadAttachmentsOnce(from: board, maxCount: maxCount)
            if !result.isEmpty {
                source = "providers"
                break
            }

            if let data = pasteboardImageData(from: board),
               let attachment
                   = attachment(fromImageData: data, filename: "paste.jpg") {
                result = [attachment]
                usedFallback = true
                source = "pasteboard-data"
                break
            }

            if let image = board.image,
               let attachment = attachment(
                   fromImage: image,
                   preferredFilename: "paste.jpg"
               ) {
                result = [attachment]
                usedFallback = true
                source = "pasteboard-image"
                break
            }
        }

        ComposerPasteLogger.loadFinished(
            count: result.count,
            attempt: lastAttempt,
            usedFallbackImage: usedFallback,
            source: source
        )
        if result.isEmpty, pasteboardHasImages {
            ComposerPasteLogger.loadEmptyAfterRetry(hasImages: true)
        }
        return result
    }

    private static func pasteboardImageData(from board: UIPasteboard) -> Data? {
        let typeCandidates = [
            UTType.png.identifier,
            UTType.jpeg.identifier,
            UTType.heic.identifier,
            UTType.heif.identifier,
            UTType.image.identifier,
            "public.png",
            "public.jpeg",
            "public.heic",
            "public.image"
        ]
        for type in typeCandidates {
            if let data = board.data(forPasteboardType: type), !data.isEmpty,
               mimeTypeForImageData(data) != nil || UIImage(data: data) != nil {
                return data
            }
        }
        for item in board.items {
            for (_, value) in item {
                if let data = value as? Data, !data.isEmpty,
                   mimeTypeForImageData(data) != nil
                       || UIImage(data: data) != nil {
                    return data
                }
                if let image = value as? UIImage {
                    return image.jpegData(compressionQuality: 0.92)
                }
            }
        }
        return nil
    }

    private static func loadAttachmentsOnce(
        from board: UIPasteboard,
        maxCount: Int
    ) async -> [PendingAttachment] {
        var result: [PendingAttachment] = []
        for provider in board.itemProviders {
            guard result.count < maxCount else { break }
            guard providerHasImage(provider) else { continue }
            if let attachment = await attachment(from: provider) {
                result.append(attachment)
            }
        }
        return result
    }

    static func attachment(from provider: NSItemProvider) async
        -> PendingAttachment? {
        // Prefer in-memory UIImage — avoids cross-process loadDataRepresentation.
        if let image = await loadObjectUIImage(from: provider) {
            return attachment(
                fromImage: image,
                preferredFilename: suggestedFilename(for: provider, data: nil)
            )
        }
        if let data = await loadImageData(from: provider) {
            let filename = suggestedFilename(for: provider, data: data)
            return attachment(fromImageData: data, filename: filename)
        }
        if let image = await loadUIImage(from: provider) {
            return attachment(
                fromImage: image,
                preferredFilename: suggestedFilename(for: provider, data: nil)
            )
        }
        if let url = await loadFileURL(from: provider) {
            return attachment(fromImageFileURL: url)
        }
        // Last resort for pasteboard/file providers — can show system Import progress.
        if let data = await loadDataRepresentation(from: provider) {
            let filename = suggestedFilename(for: provider, data: data)
            return attachment(fromImageData: data, filename: filename)
        }
        return nil
    }

    static func attachments(fromImages images: [UIImage], maxCount: Int)
        -> [PendingAttachment] {
        guard maxCount > 0 else { return [] }
        var imported: [PendingAttachment] = []
        for image in images.prefix(maxCount) {
            if let attachment = attachment(fromImage: image) {
                imported.append(attachment)
            }
        }
        ComposerPasteLogger.dropLoadFinished(count: imported.count, attempt: 1)
        return imported
    }

    /// Drop-safe load: UIImage / loadItem / fileURL only — never `loadDataRepresentation`
    /// (that API presents the system "Import N objects" sheet and often hangs on screenshot thumbs).
    static func attachments(
        fromDropProviders providers: [NSItemProvider],
        maxCount: Int
    ) async -> [PendingAttachment] {
        guard maxCount > 0, !providers.isEmpty else { return [] }
        let types = providers
            .map { $0.registeredTypeIdentifiers.joined(separator: "+") }
            .joined(separator: " | ")
        ComposerPasteLogger.dropProviders(count: providers.count, types: types)

        var imported: [PendingAttachment] = []
        for provider in providers {
            guard imported.count < maxCount else { break }
            if let attachment = await attachmentFromDrop(provider) {
                imported.append(attachment)
            }
        }
        ComposerPasteLogger.dropLoadFinished(count: imported.count, attempt: 1)
        return imported
    }

    private static func attachmentFromDrop(_ provider: NSItemProvider) async
        -> PendingAttachment? {
        if let image = await loadObjectUIImage(from: provider, timeout: 2.0) {
            return attachment(
                fromImage: image,
                preferredFilename: suggestedFilename(for: provider, data: nil)
            )
        }
        if let image = await loadUIImage(from: provider, timeout: 2.0) {
            return attachment(
                fromImage: image,
                preferredFilename: suggestedFilename(for: provider, data: nil)
            )
        }
        if let data = await loadImageData(from: provider, timeout: 2.0) {
            let filename = suggestedFilename(for: provider, data: data)
            return attachment(fromImageData: data, filename: filename)
        }
        if let url = await loadFileURL(from: provider, timeout: 2.0) {
            return attachment(fromImageFileURL: url)
        }
        return nil
    }

    static func attachment(
        fromImage image: UIImage,
        preferredFilename: String = "paste.jpg"
    ) -> PendingAttachment? {
        guard let data = image
            .jpegData(compressionQuality: 0.92) else { return nil }
        let base = displayBaseName(preferredFilename)
        let filename = "\(base).jpg"
        return writeImageAttachment(
            data: data,
            filename: filename,
            mimeType: "image/jpeg"
        )
    }

    static func attachment(
        fromImageData data: Data,
        filename: String,
        mimeType: String? = nil
    ) -> PendingAttachment? {
        guard !data.isEmpty else { return nil }

        let sniffed = mimeTypeForImageData(data)
        let declared = mimeType?.lowercased()
        let looksLikeImage = (sniffed?.hasPrefix("image/") == true)
            || (declared?.hasPrefix("image/") == true)

        // iOS screenshots often arrive as HEIC with a fake pathExtension like "57_PM"
        // (from "9.21.57_PM"). Normalize those to JPEG so thumbnails, Quick Look, and
        // backend mime guessing all work.
        let ext = (filename as NSString).pathExtension.lowercased()
        let hasRealImageExtension = knownImageExtensions.contains(ext)
        let isHeicFamily = sniffed == "image/heic" || sniffed == "image/heif"
            || declared == "image/heic" || declared == "image/heif"
        if isHeicFamily || (looksLikeImage && !hasRealImageExtension),
           let image = UIImage(data: data) {
            return attachment(fromImage: image, preferredFilename: filename)
        }

        let resolvedMime = sniffed
            ?? (declared?.hasPrefix("image/") == true ? declared : nil)
            ?? (
                hasRealImageExtension
                    ? "image/\(ext == "jpg" ? "jpeg" : ext)"
                    : nil
            )
        guard let resolvedMime, resolvedMime
            .hasPrefix("image/") else { return nil }

        let safeName = sanitizedImageFilename(filename, data: data)
        return writeImageAttachment(
            data: data,
            filename: safeName,
            mimeType: resolvedMime
        )
    }

    static func providerHasImage(_ provider: NSItemProvider) -> Bool {
        imageTypeIdentifiers
            .contains { provider.hasItemConformingToTypeIdentifier($0) }
    }
}

extension UIImage {
    /// Loads an image from disk, falling back to `Data` decode when pathExtension is wrong
    /// (e.g. HEIC screenshot named `…9.21.57_PM`).
    static func kbImage(contentsOf url: URL) -> UIImage? {
        if let image = UIImage(contentsOfFile: url.path) {
            return image
        }
        guard let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }
}
