import Foundation

/// Reads/writes DOCX at a plain-text level. DOCX has no native iOS reader/
/// writer, and a full OOXML implementation (styles, tables, images) is out
/// of scope — this covers the common case of getting text in and out.
enum DocxHelper {

    static func extractPlainText(from url: URL) throws -> String {
        let entries = try MiniZip.read(from: url)
        guard let documentEntry = entries.first(where: { $0.name == "word/document.xml" }) else {
            throw ConversionError.readFailed
        }
        guard let xml = String(data: documentEntry.data, encoding: .utf8) else {
            throw ConversionError.readFailed
        }
        return plainText(fromDocumentXML: xml)
    }

    static func writeDocx(plainText: String, to url: URL) throws {
        let escaped = xmlEscape(plainText)
        let paragraphs = escaped
            .components(separatedBy: "\n")
            .map { "<w:p><w:r><w:t xml:space=\"preserve\">\($0)</w:t></w:r></w:p>" }
            .joined()

        let documentXML = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
        <w:body>\(paragraphs)</w:body>
        </w:document>
        """

        let contentTypesXML = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
        <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
        <Default Extension="xml" ContentType="application/xml"/>
        <Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
        </Types>
        """

        let relsXML = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
        <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>
        </Relationships>
        """

        let entries = [
            MiniZip.Entry(name: "[Content_Types].xml", data: Data(contentTypesXML.utf8)),
            MiniZip.Entry(name: "_rels/.rels", data: Data(relsXML.utf8)),
            MiniZip.Entry(name: "word/document.xml", data: Data(documentXML.utf8)),
        ]

        try MiniZip.write(entries: entries, to: url)
    }

    // MARK: Helpers

    private static func plainText(fromDocumentXML xml: String) -> String {
        var result = ""
        // Convert </w:p> (paragraph end) into newlines, then strip all tags.
        let withNewlines = xml.replacingOccurrences(of: "</w:p>", with: "\n")
        var insideTag = false
        for char in withNewlines {
            if char == "<" { insideTag = true; continue }
            if char == ">" { insideTag = false; continue }
            if !insideTag { result.append(char) }
        }
        return xmlUnescape(result).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func xmlEscape(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
         .replacingOccurrences(of: "<", with: "&lt;")
         .replacingOccurrences(of: ">", with: "&gt;")
    }

    private static func xmlUnescape(_ s: String) -> String {
        s.replacingOccurrences(of: "&lt;", with: "<")
         .replacingOccurrences(of: "&gt;", with: ">")
         .replacingOccurrences(of: "&amp;", with: "&")
    }
}
