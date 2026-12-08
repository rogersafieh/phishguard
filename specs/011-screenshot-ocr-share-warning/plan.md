# Plan: Feature 011, Screenshot OCR on the phone and the shareable warning

## Technical context

Flutter 3.47 / Dart 3.13, Riverpod 3, go_router; Android minSdk 24, ABIs arm64-v8a,
armeabi-v7a and x86_64. OCR: Tesseract 5.5.1 through Tesseract4Android 4.9.0 (vendored
AAR), `tessdata_fast` models for `heb`, `ara` and `eng`. No new pub dependency, no new
server endpoint.

## Constitution check

| Principle | How this feature keeps it |
|---|---|
| I. PRD governs | PRD Amendment 008 records the owner's approval and the changed requirements |
| II. Consent before upload | OCR uploads nothing; the existing consent step is the only way text leaves, and it says the picture is not sent |
| III. Links never actionable | OCR links and share previews are plain text; nothing is tappable |
| IV. Honest uncertainty | OCR text is "read automatically and possibly wrong or incomplete"; no confidence number is shown; FR-16 calls the level an AI assessment that can be wrong; never "safe" |
| V. Language scope stated | Arabic is read, and the screen says the AI check examines Hebrew and English only |
| VI. No persistence | The picture exists in memory only; no file, cache, history or log |

## Design

```
Picker / share-in (Kotlin)          ScreenshotOcr.kt, ImageIntake.kt, MainActivity.kt
  content:// → bytes (≤10 MB) → signature + bounds check → Dart (in memory)
Reading (Kotlin, worker thread)     ScreenshotOcr.kt, TessData.kt
  models: assets → no_backup/tesseract (SHA-256) → Tesseract (LSTM, PSM auto)
  picture: Android decoder (≤4096 px) → on white → invert if dark → ×2 if narrow
  Arabic selected: second reading at 75 %, kept if it holds more confident text
  30 s watchdog → stop()
Dart                                 lib/data/ocr, lib/domain/ocr, lib/features/screenshot
  ScreenshotSession (Riverpod): idle → chosen → reading → read | failed
  review screen → S02 (text + "from a picture") → consent ("picture not sent")
FR-16                                lib/features/report/share_warning.dart
  fixed sentences ← level + reason categories → preview → MainActivity share chooser
```

Tesseract never parses a file: Android's own decoder turns the bytes into a bitmap and
Tesseract gets pixels. Leptonica's, libpng's and libjpeg's file parsers are bundled
but never given input.

## Files

- Android: `ImageIntake.kt`, `TessData.kt`, `ScreenshotOcr.kt`, `MainActivity.kt`
  (share-in of `image/png` and `image/jpeg`, share-out chooser), `AndroidManifest.xml`
  (one intent filter), `build.gradle.kts` (the AAR), `proguard-rules.pro` (keep the
  JNI classes), `libs/`, `assets/tessdata/`.
- Dart: `lib/domain/ocr/ocr_reading.dart`, `lib/data/ocr/screenshot_channel.dart`,
  `lib/data/ocr/ocr_licences.dart`, `lib/features/screenshot/*`,
  `lib/features/report/share_warning.dart`; changes to home, input, consent, report,
  sharing, app routes and the two ARB files.
- `third_party/tesseract/`: licences and the provenance record.
