import Foundation
import UniformTypeIdentifiers

/// Broad category of a file, determined from its extension / UTType.
enum FileCategory: String, CaseIterable {
    case image
    case document
    case audio
    case video
    case unknown
}

/// A single output format option shown to the user.
struct FormatOption: Identifiable, Hashable {
    let id: String        // file extension, lowercase, no dot ("png", "pdf", ...)
    let displayName: String
    let category: FileCategory

    static func == (lhs: FormatOption, rhs: FormatOption) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

enum FormatCatalog {

    // MARK: Input detection

    static let imageExtensions: Set<String> = ["jpg", "jpeg", "png", "heic", "heif", "webp", "gif", "tiff", "tif", "bmp"]
    static let documentExtensions: Set<String> = ["pdf", "docx", "txt", "rtf", "csv"]
    static let audioExtensions: Set<String> = ["mp3", "wav", "m4a", "aac", "aiff", "caf"]
    static let videoExtensions: Set<String> = ["mp4", "mov", "m4v"]

    static func category(forExtension ext: String) -> FileCategory {
        let e = ext.lowercased()
        if imageExtensions.contains(e) { return .image }
        if documentExtensions.contains(e) { return .document }
        if audioExtensions.contains(e) { return .audio }
        if videoExtensions.contains(e) { return .video }
        return .unknown
    }

    // MARK: Output options per category
    // Only formats iOS's built-in frameworks can actually WRITE are listed here.
    // (e.g. no WebP output, no MP3 output — see README for why.)

    static func outputOptions(for category: FileCategory, sourceExtension: String) -> [FormatOption] {
        switch category {
        case .image:
            return [
                FormatOption(id: "jpg", displayName: "JPEG (.jpg)", category: .image),
                FormatOption(id: "png", displayName: "PNG (.png)", category: .image),
                FormatOption(id: "heic", displayName: "HEIC (.heic)", category: .image),
                FormatOption(id: "tiff", displayName: "TIFF (.tiff)", category: .image),
                FormatOption(id: "bmp", displayName: "BMP (.bmp)", category: .image),
                FormatOption(id: "gif", displayName: "GIF (.gif)", category: .image),
            ].filter { $0.id != sourceExtension.lowercased() }

        case .document:
            var options = [
                FormatOption(id: "txt", displayName: "Plain Text (.txt)", category: .document),
                FormatOption(id: "rtf", displayName: "Rich Text (.rtf)", category: .document),
                FormatOption(id: "pdf", displayName: "PDF (.pdf)", category: .document),
                FormatOption(id: "docx", displayName: "Word (.docx, text-only)", category: .document),
            ]
            options.removeAll { $0.id == sourceExtension.lowercased() }
            return options

        case .audio:
            return [
                FormatOption(id: "m4a", displayName: "AAC (.m4a)", category: .audio),
                FormatOption(id: "wav", displayName: "WAV (.wav)", category: .audio),
                FormatOption(id: "aiff", displayName: "AIFF (.aiff)", category: .audio),
            ].filter { $0.id != sourceExtension.lowercased() }

        case .video:
            return [
                FormatOption(id: "mp4", displayName: "MP4 (.mp4)", category: .video),
                FormatOption(id: "mov", displayName: "QuickTime (.mov)", category: .video),
                FormatOption(id: "m4a", displayName: "Audio only (.m4a)", category: .audio),
            ].filter { $0.id != sourceExtension.lowercased() }

        case .unknown:
            return []
        }
    }
}

enum ConversionError: LocalizedError {
    case unsupportedInput
    case unsupportedOutput
    case readFailed
    case writeFailed
    case exportFailed(String)

    var errorDescription: String? {
        switch self {
        case .unsupportedInput: return "This file type isn't supported."
        case .unsupportedOutput: return "That output format isn't supported for this file."
        case .readFailed: return "Couldn't read the source file."
        case .writeFailed: return "Couldn't write the converted file."
        case .exportFailed(let msg): return "Conversion failed: \(msg)"
        }
    }
}
