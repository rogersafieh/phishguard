# Quickstart: Feature 011

Nothing here needs a key, an account or a paid service, and nothing here sends a
picture anywhere.

## A. Tests on the computer

```sh
flutter analyze
flutter test                      # includes test/unit/ocr, share warning, screenshot widgets
cd server && npm test             # the approved budget: real_test_budget, cost tests
```

`test/unit/ocr/ocr_vendor_integrity_test.dart` checks the vendored AAR and models
against the SHA-256 values in `third_party/tesseract/README.md` and in `TessData.kt`.

## B. On the emulator

```sh
flutter test integration_test/ocr_corpus_device_test.dart -d emulator-5556
flutter test integration_test/screenshot_share_flow_test.dart -d emulator-5556
```

- The corpus test reads 15 synthetic screenshots with the real engine and prints one
  `OCR_CORPUS|...` line each (character error, time, links, notices).
- J-011-1, the journey test: a picture drawn on the device is read by the real
  engine, reviewed, edited, sent only after consent (to a fake analysis service),
  and the report's warning goes to the real Android share sheet. Add
  `--dart-define=LIVE_SHOTS=true` to hold each step for a screenshot.

## C. By hand on the emulator or a phone (J-011-2 to J-011-4)

Install any build (`flutter build apk --debug` then `adb install -r ...`).

- **J-011-2, the photo picker:** Home → "Check a screenshot" → "Choose a picture".
  The system picker opens with no permission prompt. Pick a screenshot (on some
  Android versions, then "Done") → "Read the text" → review.
- **J-011-3, share-in from another app:** in Files or a gallery app, select a PNG or
  JPEG → Share → PhishGuard AI. The check opens with the picture chosen and unread.
  (An `adb shell am start -a android.intent.action.SEND ... --grant-read-uri-permission`
  with a media-store address is refused by Android: the shell may not grant that
  access. The app then shows "The picture could not be read", which is the correct
  outcome for an address it may not read.)
- **J-011-4, storage:** after reading, `adb shell run-as com.example.phishguard ls -R
  cache files no_backup` shows no picture: only `no_backup/tesseract/tessdata/` with
  the three models.
- **Warning:** after any report at medium, high or unknown, "Share a warning (without
  your message)" → preview → "Share…" → the Android share sheet with that exact text.

## D. Release checks

```sh
flutter build apk --release --dart-define=API_BASE_URL=http://127.0.0.1:8787 --dart-define=COMMUNITY_REPORTS_DEV=true --dart-define=OFFICIAL_REFERENCES_DEV=true
```

- The content scan of the release APK finds 0 violations (Feature 010, E).
- `aapt dump badging` lists INTERNET, ACCESS_NETWORK_STATE and the app-private
  receiver permission only: OCR and FR-16 add none.
- Installed, the release build reads a picture (the R8 keep rules hold), and the
  system log holds none of the recognised text.

## E. The first real AI test

Feature 010's quickstart, sections K (the key), R (one real request) and S (alerts),
updated for the approved budget: start the Worker with `npm run dev:real-test`.
