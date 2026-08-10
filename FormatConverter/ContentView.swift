import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @State private var showingFilePicker = false
    @State private var showingShareSheet = false
    @State private var sourceURL: URL?
    @State private var sourceExtension: String = ""
    @State private var category: FileCategory = .unknown
    @State private var outputOptions: [FormatOption] = []
    @State private var selectedFormat: FormatOption?
    @State private var isConverting = false
    @State private var convertedURL: URL?
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                header

                if let sourceURL {
                    sourcePreview(sourceURL)
                    formatPicker
                    convertButton
                } else {
                    pickFileButton
                }

                if let errorMessage {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                        .font(.footnote)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }

                Spacer()
            }
            .padding()
            .navigationTitle("Format Converter")
            .fileImporter(
                isPresented: $showingFilePicker,
                allowedContentTypes: [.item],
                allowsMultipleSelection: false
            ) { result in
                handlePickedFile(result)
            }
            .sheet(isPresented: $showingShareSheet) {
                if let convertedURL {
                    ShareSheet(items: [convertedURL])
                }
            }
        }
    }

    // MARK: Subviews

    private var header: some View {
        VStack(spacing: 8) {
            Image(systemName: "arrow.triangle.2.circlepath.circle")
                .font(.system(size: 44))
                .foregroundStyle(.tint)
            Text("Convert files fully on-device — nothing leaves your phone.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 12)
    }

    private var pickFileButton: some View {
        Button {
            showingFilePicker = true
        } label: {
            Label("Choose a File", systemImage: "doc.badge.plus")
                .frame(maxWidth: .infinity)
                .padding()
        }
        .buttonStyle(.borderedProminent)
    }

    private func sourcePreview(_ url: URL) -> some View {
        HStack {
            Image(systemName: icon(for: category))
            VStack(alignment: .leading) {
                Text(url.lastPathComponent).font(.subheadline).lineLimit(1)
                Text(category.rawValue.capitalized).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button("Change") {
                reset()
                showingFilePicker = true
            }
            .font(.caption)
        }
        .padding()
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    private var formatPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Convert to").font(.subheadline).foregroundStyle(.secondary)
            if outputOptions.isEmpty {
                Text("No supported output formats for this file.")
                    .font(.footnote).foregroundStyle(.secondary)
            } else {
                Picker("Target format", selection: $selectedFormat) {
                    ForEach(outputOptions) { option in
                        Text(option.displayName).tag(Optional(option))
                    }
                }
                .pickerStyle(.wheel)
                .frame(height: 120)
            }
        }
    }

    private var convertButton: some View {
        Button {
            convert()
        } label: {
            if isConverting {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding()
            } else {
                Label("Convert & Save", systemImage: "arrow.down.doc")
                    .frame(maxWidth: .infinity)
                    .padding()
            }
        }
        .buttonStyle(.borderedProminent)
        .disabled(selectedFormat == nil || isConverting)
    }

    // MARK: Actions

    private func handlePickedFile(_ result: Result<[URL], Error>) {
        errorMessage = nil
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            // fileImporter gives a security-scoped URL; copy it locally so we can
            // freely read it (and reread it) during conversion.
            let didAccess = url.startAccessingSecurityScopedResource()
            defer { if didAccess { url.stopAccessingSecurityScopedResource() } }

            let ext = url.pathExtension.lowercased()
            let localCopy = TempFiles.makeURL(fileExtension: ext, baseName: "source-\(UUID().uuidString)")
            do {
                if FileManager.default.fileExists(atPath: localCopy.path) {
                    try FileManager.default.removeItem(at: localCopy)
                }
                try FileManager.default.copyItem(at: url, to: localCopy)
            } catch {
                errorMessage = "Couldn't access that file."
                return
            }

            sourceURL = localCopy
            sourceExtension = ext
            category = FormatCatalog.category(forExtension: ext)
            outputOptions = FormatCatalog.outputOptions(for: category, sourceExtension: ext)
            selectedFormat = outputOptions.first

        case .failure(let error):
            errorMessage = error.localizedDescription
        }
    }

    private func convert() {
        guard let sourceURL, let selectedFormat else { return }
        isConverting = true
        errorMessage = nil

        Task {
            do {
                let resultURL: URL
                switch category {
                case .image:
                    resultURL = try ImageConverter.convert(sourceURL: sourceURL, targetExtension: selectedFormat.id)
                case .document:
                    resultURL = try DocumentConverter.convert(
                        sourceURL: sourceURL,
                        sourceExtension: sourceExtension,
                        targetExtension: selectedFormat.id
                    )
                case .audio, .video:
                    resultURL = try await MediaConverter.convert(sourceURL: sourceURL, targetExtension: selectedFormat.id)
                case .unknown:
                    throw ConversionError.unsupportedInput
                }

                await MainActor.run {
                    convertedURL = resultURL
                    isConverting = false
                    showingShareSheet = true
                }
            } catch {
                await MainActor.run {
                    isConverting = false
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    private func reset() {
        if let sourceURL { TempFiles.cleanup(sourceURL) }
        sourceURL = nil
        sourceExtension = ""
        category = .unknown
        outputOptions = []
        selectedFormat = nil
        convertedURL = nil
        errorMessage = nil
    }

    private func icon(for category: FileCategory) -> String {
        switch category {
        case .image: return "photo"
        case .document: return "doc.text"
        case .audio: return "waveform"
        case .video: return "film"
        case .unknown: return "questionmark.circle"
        }
    }
}

#Preview {
    ContentView()
}
