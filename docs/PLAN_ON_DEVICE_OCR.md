# Next capability: on-device OCR for screenshots (FR-03, FR-04, FR-05)

**Prepared:** 2026-12-08, at the end of Feature 010. **Status:** superseded. The
owner approved on-device OCR on 2026-12-08 (`docs/PRD_AMENDMENT_008_on_device_ocr.md`),
with Arabic added to Hebrew and English, and Feature 011 built it
(`specs/011-screenshot-ocr-share-warning/`). Where this plan and Feature 011 differ,
Feature 011's research record governs: Tesseract4Android is distributed through JitPack,
not Maven Central, and is vendored as a checked AAR; no picker plugin is used.

## What the PRD asks for

| | Requirement (PRD v1.0 §8, §9, NFR-02) |
|---|---|
| FR-03 | Pick a PNG or JPEG of up to 10 MB from the gallery and show a preview; an unsupported or damaged file is refused with an explanation |
| FR-04 | Before anything is sent, show what will be sent and why; nothing leaves without an explicit confirmation |
| FR-05 | Extract the text from the approved image and show it for editing. No text found: offer another image or typing it in. Never start an analysis on its own |
| US-02 | Only a second, separate confirmation starts the AI analysis of the extracted text |
| NFR-02 | On 20 valid images of up to 5 MB, Hebrew and English, dense text included: 95th percentile time to editable text ≤ 12 s; one attempt stops after 30 s |

The PRD planned OCR as a server call (`POST /v1/ocr`, provider chosen in a
feasibility trial, open question Q-01). **On the device, the screenshot never leaves
the phone.** That makes the OCR step itself need no transmission consent. The
extracted text then goes through the existing, unchanged confirmation before any
upload. The change of design needs a short PRD amendment (Constitution I), which also
drops the planned `/v1/ocr` interface.

## Engine choice

| Option | Hebrew | Licence | On device | Verdict |
|---|---|---|---|---|
| **Tesseract 5 (LSTM)** with `heb` + `eng` data | Yes | Apache-2.0 (engine and `tessdata`) | Yes | **Recommended** |
| Google ML Kit Text Recognition v2 | **No**: Latin, Chinese, Devanagari, Japanese and Korean scripts only | Free, closed source, Google's ML Kit terms | Yes | Out: no Hebrew |
| Cloud OCR (Google Cloud Vision, Azure and others) | Yes | Paid service | No | Out: sends the screenshot away, costs money, needs a processor agreement |
| Apple Vision | Not verified | OS API | Yes (iOS) | Only relevant if iOS is added; verify Hebrew first |

Integration on Android: **Tesseract4Android** (Apache-2.0, published to Maven Central as
`cz.adaptech.tesseract4android`, Tesseract 5.5 with Leptonica (BSD-2-Clause),
libjpeg and libpng, each under its own permissive licence). Two ways to reach it from
Flutter:

1. **A thin platform channel of our own** over Tesseract4Android (recommended). It is
   about one Kotlin class and gives no third-party plugin access to the image.
2. A pub.dev plugin: `tesseract_ocr` (BSD-3-Clause; Tesseract4Android on Android) or
   `flutter_tesseract_ocr` (BSD-3-Clause). Use one only if its licence file, maintenance
   and source pass review.

Language data: `heb.traineddata` and `eng.traineddata` from `tessdata_fast` (smaller,
faster) or `tessdata_best` (more accurate, slower), both Apache-2.0. The spike decides
by measurement. The files are **bundled in the app**, with their source commit and
SHA-256 recorded. Nothing is downloaded at run time.

Commercial use: Apache-2.0, BSD and libjpeg/libpng terms all allow it. The
obligations are attribution and the NOTICE text: add every component to the app's
licence page (`LicenseRegistry`). No GPL or AGPL component is acceptable.

## Privacy design (Constitution II and VI)

- **Picker:** the Android system photo picker, which needs no storage permission.
  Read the content URI into memory. Check whether the chosen picker plugin copies the
  file into the app's cache (`image_picker` does on some versions); if it does, delete
  the copy at once, and test that no file remains.
- **In memory only:** the image and the extracted text exist only while the screen is
  open. Nothing is written to disk, put in history (FR-13 forbids storing the image) or
  logged. Image metadata (EXIF, location) is never read or used.
- **No network:** the OCR code path makes no request. A test asserts zero network
  calls during recognition.
- **Then the existing flow:** the extracted text opens in S02 for editing, with the
  existing redaction help, and the existing consent screen before any upload. OCR never
  starts an analysis.
- **Honest output:** the screen says the text was read automatically and may contain
  errors, especially in mixed Hebrew/English lines and around links. The user checks it
  against the screenshot, which stays visible beside the text.

## Hebrew and English specifics to test

- Logical order of Hebrew output, mixed Hebrew/English/number lines, and right-to-left
  punctuation. Display reuses `contentDirection` and the bidi isolation already in
  place.
- Links and numbers: OCR can silently change one character of a domain
  (`rn` → `m`, `0` → `o`). The link check must then run on the text the user
  confirmed, and the UI must not present an OCR'd domain as the real one.
- Screenshot clutter: status bar, timestamps, app chrome. Version 1 reads the whole
  image and the user deletes the extra text. Cropping is a later step.

## Phases

1. **Specification and amendment.** A new feature spec. A PRD amendment recording
   on-device OCR and the removal of `/v1/ocr`. A synthetic test corpus: chat-bubble
   screenshots rendered in Flutter tests, in Hebrew, English and mixed, dense and
   sparse. **No real messages.**
2. **Spike (measured, discarded afterwards).** Tesseract4Android in the app,
   `fast` against `best`. Measure character error rate on the corpus, time on the
   emulator and on a low-end phone against NFR-02, and the size added to the APK per ABI.
3. **Picker and preview (FR-03).** Formats, 10 MB limit, damaged files, cancel.
   Nothing on disk.
4. **Recognition behind an interface.** `TextRecognizer` with a fake for unit tests.
   Runs off the UI thread, cancellable, stops after 30 s. Empty result → "another
   image or type it" (FR-05).
5. **Flow into S02** and the existing consent. Device journeys in both languages,
   TalkBack and 200 % text.
6. **Privacy and release checks.** No network during OCR, no file left behind, no
   text in logs. Licence page complete. The release APK scan extended to the new
   assets.

## Owner decisions needed

- Approve the PRD amendment (on-device OCR replaces the planned server OCR).
- Accept the added APK size, which the spike will measure.
- Confirm Android only for now (iOS would need its own Hebrew engine check).

## Sources checked (2026-12-08)

- ML Kit Text Recognition v2 languages:
  <https://developers.google.com/ml-kit/vision/text-recognition/v2/languages>
- Tesseract4Android (licence, bundled versions):
  <https://github.com/adaptech-cz/Tesseract4Android>
- `tessdata_best` / `tessdata_fast` (Apache-2.0):
  <https://github.com/tesseract-ocr/tessdata_best>,
  <https://github.com/tesseract-ocr/tessdata_fast>
- Flutter plugins: <https://pub.dev/packages/tesseract_ocr>,
  <https://pub.dev/packages/flutter_tesseract_ocr>

Re-check each licence file at the version actually adopted.
