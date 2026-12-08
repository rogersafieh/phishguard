# Tasks: Feature 011, Screenshot OCR on the phone and the shareable warning

Status: `[x]` done and verified · `[ ]` open · **[Owner]** needs the owner.
Commits are local on `011-screenshot-ocr-share-warning`; nothing is pushed or merged.

## Phase 1: Approved decisions

- [x] T1101 The 50-cent test budget: fallback ceiling 50 cents, `npm run dev:real-test`
      forcing the ceiling, the 50/80/100 % alerts and no webhook; tests. `198082b`
- [x] T1102 PRD Amendment 008: OCR on the phone, Hebrew, Arabic and English, no image
      transmission, FR-16; `/v1/ocr` dropped.

## Phase 2: Dependency review

- [x] T1103 Tesseract4Android 4.9.0 (JitPack), Tesseract 5.5.1, Leptonica 1.85.0,
      libjpeg 9f, libpng 1.6.48: licences, provenance, SHA-256, 16 KB alignment,
      ABIs (R-011-OCR-1, -3, -9).
- [x] T1104 `tessdata_fast` heb, ara, eng vendored and hash-checked (R-011-OCR-2).
- [x] T1105 Licence page entries, with the IJG statement first.

## Phase 3: OCR on the phone

- [x] T1106 `ImageIntake.kt`: `content://` only, 10 MB, signature, bounds.
- [x] T1107 `TessData.kt`: models copied once to no-backup storage, SHA-256 checked.
- [x] T1108 `ScreenshotOcr.kt`: picker without permission, reading on a worker
      thread, 30-second stop, user stop, image preparation.
- [x] T1109 Share-in of PNG and JPEG (`MainActivity.kt`, manifest).
- [x] T1110 Dart: reading model, channel, session, review screen, S02 and consent
      notices, home entry.
- [x] T1111 Corpus on the emulator; the Arabic dropped-line fix (second reading at
      75 %) (R-011-OCR-4).
- [x] T1112 The engine's direction marks removed (R-011-OCR-5); wrapped-link notice
      (R-011-OCR-6); Arabic notice floor of 5 letters (R-011-OCR-7).

## Phase 4: FR-16

- [x] T1113 Fixed-sentence warning, last check, preview sheet, Android chooser
      (PhishGuard excluded), not offered at low.

## Phase 5: Verification

- [x] T1114 Unit and widget tests (reading, channel, session, vendor integrity,
      licences, warning for all 128 category sets in both languages, screenshot flow,
      shared picture, report button and sheet). `flutter test`: all pass.
- [x] T1115 Device: OCR corpus (33 tests), J-011-1 journey to the real share sheet,
      J-011-2 photo picker, J-011-3 share from Files, J-011-4 no stored picture, and
      the full device regression: 14 files, 94 tests, all passing on the final code
      (emulator-5556, API 37; the three live-Worker files against the stand-in
      Worker and the production entry with no key). One tap in
      `link_check_flow_test` missed once, on the first keyboard use after the
      emulator booted, and passed 8/8 on rerun. With PhishGuard installed and
      accepting shared text, the share sheet's full list does not offer PhishGuard.
- [x] T1116 Release APK: content scan 0, no new permission, OCR works after R8, no
      recognised text in the system log, size measured (R-011-OCR-10).
- [x] T1117 Phone-test profile APK rebuilt with SHA256SUMS:
      `%LOCALAPPDATA%\phishguard-builds\011-screenshot-ocr-share-warning\`,
      SHA-256 `2ab5c3e5667d55d8f68dced323693a47e6507011192c666f81698778bab1096d`.

## Open

- [ ] **[Owner]** Physical-device pass, including a low-end phone for NFR-02's
      95th-percentile reading time on 20 real screenshots.
- [ ] Measure `tessdata_best` on mixed Hebrew/English lines before a public release
      (R-011-OCR-2).
- [ ] **[Owner]** The first real AI request, when authorised (Feature 010 quickstart
      K and R, with `npm run dev:real-test`).
