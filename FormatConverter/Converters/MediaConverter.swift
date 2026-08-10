import Foundation
import AVFoundation

enum MediaConverter {

    /// Converts audio/video at `sourceURL` to `targetExtension`.
    /// - m4a/mp4/mov: uses AVAssetExportSession (re-encodes with system presets).
    /// - wav/aiff: uses AVAssetReader/AVAssetWriter to produce uncompressed PCM,
    ///   since AVAssetExportSession has no PCM preset.
    static func convert(sourceURL: URL, targetExtension: String) async throws -> URL {
        let asset = AVURLAsset(url: sourceURL)
        let ext = targetExtension.lowercased()

        switch ext {
        case "m4a", "mp4", "mov":
            return try await exportWithPreset(asset: asset, targetExtension: ext)
        case "wav", "aiff":
            return try await exportPCM(asset: asset, targetExtension: ext)
        default:
            throw ConversionError.unsupportedOutput
        }
    }

    // MARK: Preset-based export (lossy re-encode)

    private static func exportWithPreset(asset: AVURLAsset, targetExtension: String) async throws -> URL {
        let outputURL = TempFiles.makeURL(fileExtension: targetExtension)

        let (presetName, fileType): (String, AVFileType) = {
            switch targetExtension {
            case "m4a": return (AVAssetExportPresetAppleM4A, .m4a)
            case "mov": return (AVAssetExportPresetHighestQuality, .mov)
            default: return (AVAssetExportPresetHighestQuality, .mp4) // mp4
            }
        }()

        guard let exportSession = AVAssetExportSession(asset: asset, presetName: presetName) else {
            throw ConversionError.exportFailed("Could not create export session")
        }
        exportSession.outputURL = outputURL
        exportSession.outputFileType = fileType

        await exportSession.export()

        guard exportSession.status == .completed else {
            let message = exportSession.error?.localizedDescription ?? "unknown error"
            throw ConversionError.exportFailed(message)
        }
        return outputURL
    }

    // MARK: Uncompressed PCM export (WAV / AIFF)

    private static func exportPCM(asset: AVURLAsset, targetExtension: String) async throws -> URL {
        guard let track = try await asset.loadTracks(withMediaType: .audio).first else {
            throw ConversionError.exportFailed("No audio track found")
        }

        let outputURL = TempFiles.makeURL(fileExtension: targetExtension)
        let fileType: AVFileType = targetExtension == "wav" ? .wav : .aiff

        let reader = try AVAssetReader(asset: asset)
        let readerSettings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
        ]
        let readerOutput = AVAssetReaderTrackOutput(track: track, outputSettings: readerSettings)
        reader.add(readerOutput)

        let writer = try AVAssetWriter(outputURL: outputURL, fileType: fileType)
        let writerSettings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
            AVSampleRateKey: 44100,
            AVNumberOfChannelsKey: 2,
        ]
        let writerInput = AVAssetWriterInput(mediaType: .audio, outputSettings: writerSettings)
        writerInput.expectsMediaDataInRealTime = false
        writer.add(writerInput)

        reader.startReading()
        writer.startWriting()
        writer.startSession(atSourceTime: .zero)

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            let queue = DispatchQueue(label: "media.pcm.export")
            writerInput.requestMediaDataWhenReady(on: queue) {
                while writerInput.isReadyForMoreMediaData {
                    if let buffer = readerOutput.copyNextSampleBuffer() {
                        writerInput.append(buffer)
                    } else {
                        writerInput.markAsFinished()
                        writer.finishWriting {
                            if writer.status == .completed {
                                continuation.resume(returning: ())
                            } else {
                                continuation.resume(throwing: ConversionError.exportFailed(
                                    writer.error?.localizedDescription ?? "PCM export failed"
                                ))
                            }
                        }
                        break
                    }
                }
            }
        }

        return outputURL
    }
}
