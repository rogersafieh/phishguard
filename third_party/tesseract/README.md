# Tesseract OCR on the device (Feature 011, PRD Amendment 008)

**What:** the text reader for screenshots (FR-03, FR-05). It runs on the phone. The
picture is never sent anywhere, and no file of it is written.

**Used for:** reading Hebrew, Arabic and English text from a picture the user chose,
so they can check it, correct it and then send the text, not the picture, through
the existing consent step.

## Components

| Component | Version | Licence | Where it is |
|---|---|---|---|
| Tesseract4Android (Java/JNI wrapper, prebuilt `.so` for 4 ABIs) | **4.9.0**, standard (single-threaded) variant | Apache-2.0 | `android/app/libs/tesseract4android-4.9.0.aar` |
| Tesseract OCR (inside the AAR) | 5.5.1 | Apache-2.0 | `libtesseract.so` |
| Leptonica (inside the AAR) | 1.85.0 | BSD-2-Clause | `libleptonica.so` |
| libjpeg (inside the AAR) | IJG v9f | IJG licence | `libjpeg.so` |
| libpng (inside the AAR) | 1.6.48 | PNG Reference Library License v2 | `libpngx.so` |
| `tessdata_fast` models: `heb`, `ara`, `eng` | commit `87416418657359cb625c412a48b6e1d6d41c29bd` | Apache-2.0 | `android/app/src/main/assets/tessdata/` |

All of them allow commercial use. Their conditions are notices, all met by
`LicenseRegistry` entries (`lib/data/ocr/ocr_licences.dart`, shown on the app's licence
page): the Apache-2.0 text, Leptonica's BSD notice, libpng's notice, and libjpeg's
required sentence, "this software is based in part on the work of the Independent
JPEG Group". No GPL, LGPL or AGPL component is included.

## Where each file came from (retrieved 2026-12-08)

- The AAR: `https://jitpack.io/cz/adaptech/tesseract4android/tesseract4android/4.9.0/tesseract4android-4.9.0.aar`,
  the build of GitHub tag `4.9.0` (released 2025-06-11) of
  <https://github.com/adaptech-cz/Tesseract4Android>, which is not archived and is
  still maintained (last push 2026-02-05). Versions of the bundled libraries: the
  project's README at that tag, and `tesseract/src/VERSION` (5.5.1).
- The models: `https://raw.githubusercontent.com/tesseract-ocr/tessdata_fast/<commit>/<lang>.traineddata`.
- Licence texts: `LICENSE` at the tag (Apache-2.0; byte-for-byte the same terms as
  Tesseract's and `tessdata_fast`'s own `LICENSE`, apart from blank lines),
  `leptonica-license.txt`, libpng's `LICENSE`, and the "LEGAL ISSUES" section of
  libjpeg's `README`, all from the `4.9.0` tag.

The AAR is kept in the repository rather than fetched from JitPack at build time, so
a build cannot pick up a changed artifact.

## SHA-256

`test/unit/ocr/ocr_vendor_integrity_test.dart` checks these. The app checks the three
models again on the phone before it uses them (`TessData.kt`).

| File | Size (bytes) | SHA-256 |
|---|---|---|
| `tesseract4android-4.9.0.aar` | 12,848,454 | `bce5d6413a1a5ae3d7240033fbbc851ba3217d0a08d9769400e17a077f42cb2a` |
| `heb.traineddata` | 961,404 | `11f9e43ab227f786352a50f75c94c2e9906f1baba86d93276da19da7ce0904db` |
| `ara.traineddata` | 1,432,056 | `e3206d3dc87fd50c24a0fb9f01838615911d25168f4e64415244b67d2bb3e729` |
| `eng.traineddata` | 4,113,088 | `7d4322bd2a7749724879683fc3912cb542f19906c83bcc1a52132556427170b2` |

## Android compatibility

- **Minimum API:** the AAR declares 21; the app's minimum is 24.
- **Permissions:** the AAR's manifest requests none. The app adds none for this
  feature: pictures come from the system photo picker (no storage permission) or from
  a share the user makes.
- **16 KB pages** (Android 15 and later): every `LOAD` segment of the `arm64-v8a` and
  `x86_64` libraries is aligned to 16,384 bytes. The `armeabi-v7a` and `x86`
  libraries use 4 KB, which 32-bit code may.
- **ABIs packaged:** `arm64-v8a`, `armeabi-v7a` and `x86_64`, as for the rest of the
  app. Flutter's ABI filter drops the AAR's `x86` copy.
- **R8:** native code calls back into the wrapper's Java classes by name, so
  `android/app/proguard-rules.pro` keeps them.

## Security

- **Tesseract never parses a file from the user.** Android's own decoder
  (`BitmapFactory`, kept up to date with the system) turns the picture into pixels.
  The wrapper copies those pixels into Leptonica (`ReadFile.readBitmap`). The bundled
  libjpeg and libpng are linked, but no app code path hands them a file.
- Before decoding, the picture must start with a PNG or JPEG signature, be at most
  10 MB and have at most 50 megapixels. It is then decoded at most 4,096 pixels on
  its longer side.
- Only `content://` addresses are read from a share. A `file://` address is refused,
  so another app cannot point PhishGuard at its own private files.
- A model whose SHA-256 differs is never loaded: the copy is replaced, or reading
  stops with "not available on this phone".
- One reading at a time, on a worker thread, stopped after 30 s.

## Size

Measured in the release APK (details: `specs/011-screenshot-ocr-share-warning/research.md`,
R-011-OCR-10):

| | arm64-v8a | armeabi-v7a | x86_64 |
|---|---|---|---|
| Native libraries (Tesseract, Leptonica, libjpeg, libpng) | 7.5 MB | 5.5 MB | 7.9 MB |

The three models add 6.5 MB, stored compressed as 3.2 MB in the APK. They are also
copied once into the app's private no-backup folder, because Tesseract reads them from
a path: about 17 MB in all on an arm64 phone.
