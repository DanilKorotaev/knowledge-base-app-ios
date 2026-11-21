import Foundation
import UIKit
import UniformTypeIdentifiers

extension ClipboardMediaImporter {
    static let imageTypeIdentifiers: [String] = [
        UTType.image.identifier,
        UTType.jpeg.identifier,
        UTType.png.identifier,
        UTType.heic.identifier,
        UTType.heif.identifier,
        UTType.gif.identifier,
        UTType.webP.identifier
    ]

    static let knownImageExtensions: Set<String> = [
        "jpg", "jpeg", "png", "heic", "heif", "gif", "webp"
    ]

    static func writeImageAttachment(
        data: Data,
        filename: String,
        mimeType: String
    ) -> PendingAttachment? {
        let dest = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(UUID().uuidString)-\(filename)")
        do {
            try data.write(to: dest)
            return PendingAttachment(
                localURL: dest,
                kind: .image,
                filename: filename,
                mimeType: mimeType,
                fileSize: Int64(data.count)
            )
        } catch {
            return nil
        }
    }

    static func attachment(fromImageFileURL url: URL) -> PendingAttachment? {
        let didAccess = url.startAccessingSecurityScopedResource()
        defer {
            if didAccess { url.stopAccessingSecurityScopedResource() }
        }
        guard let data = try? Data(contentsOf: url) else { return nil }
        let filename = url.lastPathComponent.isEmpty
            ? "paste.jpg" : url.lastPathComponent
        // Prefer magic-byte sniff over pathExtension — screenshot names often end in "57_PM".
        let sniffed = mimeTypeForImageData(data)
        let pathMime = url.kbPreferredMIMEType
        let mime = sniffed ?? (pathMime.hasPrefix("image/") ? pathMime : nil)
        guard let mime, mime.hasPrefix("image/") else {
            // Last resort: UIImage can still decode HEIC without a real extension.
            guard UIImage(data: data) != nil else { return nil }
            return attachment(
                fromImageData: data,
                filename: filename,
                mimeType: "image/heic"
            )
        }
        return attachment(
            fromImageData: data,
            filename: filename,
            mimeType: mime
        )
    }

    static func loadObjectUIImage(
        from provider: NSItemProvider,
        timeout: TimeInterval = 3.0
    ) async -> UIImage? {
        guard provider.canLoadObject(ofClass: UIImage.self) else { return nil }
        return await withTimeout(timeout) { continuation in
            _ = provider.loadObject(ofClass: UIImage.self) { object, _ in
                continuation(object as? UIImage)
            }
        }
    }

    static func loadDataRepresentation(from provider: NSItemProvider) async
        -> Data? {
        for type in imageTypeIdentifiers where provider
            .hasItemConformingToTypeIdentifier(type) {
            let data: Data? = await withTimeout(4.0) { continuation in
                _ = provider.loadDataRepresentation(
                    forTypeIdentifier: type
                ) { data, _ in
                    continuation(data)
                }
            }
            if let data, !data.isEmpty {
                return data
            }
        }
        return nil
    }

    static func loadImageData(
        from provider: NSItemProvider,
        timeout: TimeInterval = 3.0
    ) async -> Data? {
        for type in imageTypeIdentifiers where provider
            .hasItemConformingToTypeIdentifier(type) {
            if let data = await loadData(
                from: provider,
                typeIdentifier: type,
                timeout: timeout
            ) {
                return data
            }
        }
        return nil
    }

    static func loadUIImage(
        from provider: NSItemProvider,
        timeout: TimeInterval = 3.0
    ) async -> UIImage? {
        let type = UTType.image.identifier
        guard provider
            .hasItemConformingToTypeIdentifier(type) else { return nil }
        return await withTimeout(timeout) { continuation in
            provider
                .loadItem(forTypeIdentifier: type, options: nil) { item, _ in
                    if let image = item as? UIImage {
                        continuation(image)
                    } else if let data = item as? Data,
                        let image = UIImage(data: data) {
                        continuation(image)
                    } else if let url = item as? URL, let data
                        = try? Data(contentsOf: url),
                        let image = UIImage(data: data) {
                        continuation(image)
                    } else {
                        continuation(nil)
                    }
                }
        }
    }

    static func loadFileURL(
        from provider: NSItemProvider,
        timeout: TimeInterval = 3.0
    ) async -> URL? {
        let type = UTType.fileURL.identifier
        guard provider
            .hasItemConformingToTypeIdentifier(type) else { return nil }
        return await withTimeout(timeout) { continuation in
            provider
                .loadItem(forTypeIdentifier: type, options: nil) { item, _ in
                    if let url = item as? URL {
                        continuation(url)
                    } else if let data = item as? Data,
                              let url = URL(
                                  dataRepresentation: data,
                                  relativeTo: nil
                              ) {
                        continuation(url)
                    } else {
                        continuation(nil)
                    }
                }
        }
    }

    static func loadData(
        from provider: NSItemProvider,
        typeIdentifier: String,
        timeout: TimeInterval = 3.0
    ) async -> Data? {
        await withTimeout(timeout) { continuation in
            provider.loadItem(
                forTypeIdentifier: typeIdentifier,
                options: nil
            ) { item, _ in
                if let data = item as? Data {
                    continuation(data)
                } else if let url = item as? URL, let data
                    = try? Data(contentsOf: url) {
                    continuation(data)
                } else if let image = item as? UIImage {
                    continuation(
                        image.pngData() ?? image
                            .jpegData(compressionQuality: 0.92)
                    )
                } else {
                    continuation(nil)
                }
            }
        }
    }

    /// Resume-once wrapper so hung NSItemProvider loads cannot block the UI forever
    /// (and keep the system Import progress sheet up).
    static func withTimeout<T>(
        _ seconds: TimeInterval,
        _ start: (@escaping (T?) -> Void) -> Void
    ) async -> T? {
        await withCheckedContinuation { continuation in
            let lock = NSLock()
            var resumed = false
            let finish: (T?) -> Void = { value in
                lock.lock()
                defer { lock.unlock() }
                guard !resumed else { return }
                resumed = true
                continuation.resume(returning: value)
            }
            start(finish)
            DispatchQueue.global(qos: .userInitiated)
                .asyncAfter(deadline: .now() + seconds) {
                    finish(nil)
                }
        }
    }

    static func suggestedFilename(for provider: NSItemProvider, data: Data?)
        -> String {
        if let suggested = provider.suggestedName?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !suggested.isEmpty {
            return sanitizedImageFilename(suggested, data: data)
        }
        let ext = fileExtension(for: data) ?? "jpg"
        return "paste.\(ext)"
    }

    /// Strips fake extensions like `57_PM` and appends a real image extension from sniffed bytes.
    static func sanitizedImageFilename(_ raw: String, data: Data?) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let extFromData = fileExtension(for: data) ?? "jpg"
        if trimmed.isEmpty {
            return "paste.\(extFromData)"
        }
        let ns = trimmed as NSString
        let ext = ns.pathExtension.lowercased()
        if knownImageExtensions.contains(ext) {
            return trimmed
        }
        let base = ext.isEmpty ? trimmed : ns.deletingPathExtension
        let safeBase = base.trimmingCharacters(in: .whitespacesAndNewlines)
        return "\((safeBase.isEmpty ? "paste" : safeBase)).\(extFromData)"
    }

    static func displayBaseName(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "paste" }
        let ns = trimmed as NSString
        let ext = ns.pathExtension.lowercased()
        if knownImageExtensions.contains(ext) || ext == "jpeg" {
            let base = ns.deletingPathExtension
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return base.isEmpty ? "paste" : base
        }
        if ext.isEmpty {
            return trimmed
        }
        // Fake extension (e.g. "57_PM") — keep the stem before it.
        let base = ns.deletingPathExtension
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return base.isEmpty ? "paste" : base
    }

    static func fileExtension(for data: Data?) -> String? {
        guard let data, let mime
            = mimeTypeForImageData(data) else { return nil }
        switch mime {
        case "image/png": return "png"
        case "image/jpeg": return "jpg"
        case "image/gif": return "gif"
        case "image/webp": return "webp"
        case "image/heic", "image/heif": return "heic"
        default: return nil
        }
    }

    static func mimeTypeForImageData(_ data: Data) -> String? {
        guard data.count >= 12 else { return nil }
        let bytes = [UInt8](data.prefix(12))
        if bytes.starts(with: [0x89, 0x50, 0x4E, 0x47]) { return "image/png" }
        if bytes.starts(with: [0xFF, 0xD8, 0xFF]) { return "image/jpeg" }
        if bytes.starts(with: [0x47, 0x49, 0x46, 0x38]) { return "image/gif" }
        if bytes.count >= 12,
           Array(
               bytes[4 ..< 8]
           ) == [0x66, 0x74, 0x79, 0x70] { // ftyp → HEIC/HEIF family
            return "image/heic"
        }
        if bytes.starts(with: [0x52, 0x49, 0x46, 0x46]),
           Array(bytes[8 ..< 12]) == [0x57, 0x45, 0x42, 0x50] {
            return "image/webp"
        }
        return nil
    }
}
