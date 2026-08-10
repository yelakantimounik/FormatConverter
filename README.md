# Format Converter (iOS, SwiftUI)

A free, fully **on-device** file converter. No servers, no third-party SDKs,
no network requests, anywhere — every conversion runs locally using Apple's
built-in frameworks (ImageIO, PDFKit, AVFoundation, Foundation). Nothing you
convert ever leaves the phone.

## What's included

```
FormatConverter/
  FormatConverterApp.swift        entry point
  ContentView.swift                main UI: pick file -> choose format -> convert -> share/save
  Models/
    ConversionModels.swift         file-category detection + supported-format matrix
  Converters/
    ImageConverter.swift           JPEG/PNG/HEIC/TIFF/BMP/GIF via ImageIO
    DocumentConverter.swift        TXT/RTF/PDF/DOCX/CSV orchestration
    DocxHelper.swift                minimal DOCX (zip+XML) reader/writer, plain-text level
    MediaConverter.swift           audio/video via AVFoundation
  Utilities/
    MiniZip.swift                  tiny dependency-free ZIP reader/writer (used by DOCX)
    TempFiles.swift                temp file helpers
  Views/
    ShareSheet.swift               system share sheet for saving the result to Files/AirDrop
README.md
```

## How to build it

This zip is a **ready-to-open Xcode project** — no manual project setup
needed.

1. Unzip, then double-click `FormatConverter.xcodeproj`. It opens directly
   in Xcode.
2. Select a simulator (e.g. iPhone 15) from the run destination dropdown at
   the top of the Xcode window.
3. Press **Cmd+R** (or the ▶ button) to build and run.

Deployment target is set to iOS 16+ (the code uses `NavigationStack` and
Swift Concurrency / async-await). No extra capabilities, entitlements, or
Info.plist permission strings are required — the app uses the system Files
picker and share sheet, not Photos or the microphone.

If you'd rather build the project by hand instead of using this generated
`.xcodeproj` (e.g. to fold it into an existing project): create a new
iOS App (SwiftUI) target in Xcode, then drag the `FormatConverter` source
folder in with "Copy items if needed" and "Create groups" checked.

**Note:** this `.xcodeproj` was hand-generated (not exported from a real
Xcode session), since it was put together outside of Xcode itself. It's been
checked for structural correctness — valid syntax, no dangling references —
but if Xcode reports anything odd on first open, paste the exact error here.

## Supported conversions

| Category | Input formats | Output formats |
|---|---|---|
| Images | jpg, png, heic, heif, webp, gif, tiff, bmp | jpg, png, heic, tiff, bmp, gif |
| Documents | pdf, docx, txt, rtf, csv | txt, rtf, pdf, docx |
| Audio | mp3, wav, m4a, aac, aiff, caf | m4a (AAC), wav, aiff |
| Video | mp4, mov, m4v | mp4, mov, m4a (audio extract) |

## Known limitations (platform limits, not implementation shortcuts)

- **WebP is input-only.** iOS's ImageIO can decode WebP but has no WebP
  encoder, so it can't be produced as an output. If you want WebP output
  a third-party encoder (e.g. `libwebp` compiled in) would be required.
- **MP3 is input-only.** iOS's audio stack can decode MP3 but has no
  built-in MP3 encoder (licensing, historically). Convert to M4A (AAC)
  or WAV instead.
- **DOCX support is plain-text level.** There's no built-in DOCX
  reader/writer on iOS, so `DocxHelper.swift` implements just enough of the
  ZIP + OOXML format to round-trip plain text. Bold/italic, tables, images,
  and complex formatting in a source .docx will be flattened to plain text;
  a generated .docx will be plain paragraphs only. If you need full
  fidelity, that means integrating a real OOXML library later.
- **PDF text extraction** pulls text only — it won't preserve original
  layout/columns, and scanned/image-only PDFs will yield empty text (would
  need on-device OCR via `VisionKit`/`Vision` to handle those — a natural
  next feature).
- **Large video files** run through `AVAssetExportSession`, which re-encodes
  — expect it to take real time and CPU/battery for long clips, same as any
  local video conversion.

## Possible next steps

- Add `Vision`/`VNRecognizeTextRequest` OCR for scanned PDFs and images.
- Batch conversion (multiple files at once).
- A proper DOCX writer that preserves bold/italic/headings from `RTF`
  attributes instead of flattening to plain text.
- App Store: this app's local-only design is a strong privacy story worth
  highlighting — "no data collected" in App Privacy details.
