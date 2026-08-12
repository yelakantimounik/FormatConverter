import Foundation

enum TempFiles {
    /// Creates a unique URL in the app's temporary directory with the given extension.
    /// Caller is responsible for the file existing there before it's shared/exported.
    static func makeURL(fileExtension: String, baseName: String = UUID().uuidString) -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent(baseName)
            .appendingPathExtension(fileExtension)
    }

    static func cleanup(_ url: URL) {
        try? FileManager.default.removeItem(at: url)
    }
}
