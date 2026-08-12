import Foundation
import ImageIO
import UniformTypeIdentifiers

enum ImageConverter {

    /// Converts an image file at `sourceURL` to `targetExtension` and writes the
    /// result to a temp file, returning its URL.
    static func convert(sourceURL: URL, targetExtension: String) throws -> URL {
        guard let source = CGImageSourceCreateWithURL(sourceURL as CFURL, nil) else {
            throw ConversionError.readFailed
        }
        guard let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw ConversionError.readFailed
        }

        guard let utType = Self.utType(forExtension: targetExtension) else {
            throw ConversionError.unsupportedOutput
        }

        let outputURL = TempFiles.makeURL(fileExtension: targetExtension)

        guard let destination = CGImageDestinationCreateWithURL(
            outputURL as CFURL, utType.identifier as CFString, 1, nil
        ) else {
            throw ConversionError.writeFailed
        }

        // Reasonable defaults; JPEG/HEIC benefit from an explicit quality value.
        var properties: [CFString: Any] = [:]
        if targetExtension.lowercased() == "jpg" || targetExtension.lowercased() == "jpeg" {
            properties[kCGImageDestinationLossyCompressionQuality] = 0.9
        }
        if targetExtension.lowercased() == "heic" {
            properties[kCGImageDestinationLossyCompressionQuality] = 0.85
        }

        CGImageDestinationAddImage(destination, cgImage, properties as CFDictionary)

        guard CGImageDestinationFinalize(destination) else {
            throw ConversionError.writeFailed
        }

        return outputURL
    }

    private static func utType(forExtension ext: String) -> UTType? {
        switch ext.lowercased() {
        case "jpg", "jpeg": return .jpeg
        case "png": return .png
        case "heic": return .heic
        case "tiff", "tif": return .tiff
        case "bmp": return .bmp
        case "gif": return .gif
        default: return nil
        }
    }
}
