import Foundation
import UIKit
import PDFKit

enum DocumentConverter {

    static func convert(sourceURL: URL, sourceExtension: String, targetExtension: String) throws -> URL {
        let text = try extractText(from: sourceURL, extension: sourceExtension)
        return try write(text: text, targetExtension: targetExtension)
    }

    // MARK: Extraction (any supported doc -> plain text)

    private static func extractText(from url: URL, extension ext: String) throws -> String {
        switch ext.lowercased() {
        case "txt", "csv":
            guard let text = try? String(contentsOf: url, encoding: .utf8) else {
                throw ConversionError.readFailed
            }
            return text

        case "rtf":
            let data = try Data(contentsOf: url)
            let attributed = try NSAttributedString(
                data: data,
                options: [.documentType: NSAttributedString.DocumentType.rtf],
                documentAttributes: nil
            )
            return attributed.string

        case "pdf":
            guard let doc = PDFDocument(url: url) else { throw ConversionError.readFailed }
            var text = ""
            for i in 0..<doc.pageCount {
                if let page = doc.page(at: i), let pageText = page.string {
                    text += pageText + "\n"
                }
            }
            return text

        case "docx":
            return try DocxHelper.extractPlainText(from: url)

        default:
            throw ConversionError.unsupportedInput
        }
    }

    // MARK: Writing (plain text -> any supported doc)

    private static func write(text: String, targetExtension: String) throws -> URL {
        let outputURL = TempFiles.makeURL(fileExtension: targetExtension)

        switch targetExtension.lowercased() {
        case "txt", "csv":
            try text.write(to: outputURL, atomically: true, encoding: .utf8)

        case "rtf":
            let attributed = NSAttributedString(string: text, attributes: [.font: UIFont.systemFont(ofSize: 12)])
            let data = try attributed.data(
                from: NSRange(location: 0, length: attributed.length),
                documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]
            )
            try data.write(to: outputURL)

        case "pdf":
            try writePDF(text: text, to: outputURL)

        case "docx":
            try DocxHelper.writeDocx(plainText: text, to: outputURL)

        default:
            throw ConversionError.unsupportedOutput
        }

        return outputURL
    }

    private static func writePDF(text: String, to url: URL) throws {
        let pageWidth: CGFloat = 612   // US Letter, 72 dpi
        let pageHeight: CGFloat = 792
        let margin: CGFloat = 48
        let pageRect = CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)
        let textRect = pageRect.insetBy(dx: margin, dy: margin)

        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)
        let attributed = NSAttributedString(
            string: text,
            attributes: [.font: UIFont.systemFont(ofSize: 12)]
        )
        let framesetter = CTFramesetterCreateWithAttributedString(attributed)

        var data: Data
        do {
            data = try renderer.pdfData { context in
                var textPosition = 0
                let fullLength = attributed.length
                repeat {
                    context.beginPage()
                    let path = CGPath(rect: textRect, transform: nil)
                    let frame = CTFramesetterCreateFrame(
                        framesetter,
                        CFRangeMake(textPosition, 0),
                        path,
                        nil
                    )
                    context.cgContext.saveGState()
                    context.cgContext.translateBy(x: 0, y: pageHeight)
                    context.cgContext.scaleBy(x: 1, y: -1)
                    CTFrameDraw(frame, context.cgContext)
                    context.cgContext.restoreGState()

                    let visibleRange = CTFrameGetVisibleStringRange(frame)
                    textPosition += visibleRange.length
                } while textPosition < fullLength
            }
        } catch {
            throw ConversionError.writeFailed
        }

        try data.write(to: url)
    }
}
