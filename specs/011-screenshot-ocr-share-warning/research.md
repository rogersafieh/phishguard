# Research: Feature 011

Every figure here was measured on 2026-12-08, on emulator-5556 (Android API 37,
x86_64, 4 cores) unless stated otherwise. Component provenance, versions and SHA-256
values: `third_party/tesseract/README.md` (checked by
`test/unit/ocr/ocr_vendor_integrity_test.dart`).

## R-011-OCR-1 Engine and integration

**Decision:** Tesseract 5.5.1 through Tesseract4Android 4.9.0, reached through a
platform channel of our own (`ScreenshotOcr.kt`). No Flutter OCR or picker plugin.

- Google ML Kit text recognition has no Hebrew or Arabic script. Cloud OCR would send
  the picture away and cost money. Both are out.
- Tesseract4Android is published on **JitPack**
  (`cz.adaptech.tesseract4android:tesseract4android:4.9.0`), not Maven Central (404
  there). The AAR is **vendored** (`android/app/libs/`) with its SHA-256 recorded, so a
  build never fetches it and a changed file fails the integrity test.
- Our own channel keeps the picture's bytes inside code we wrote and review: no
  third-party plugin sees them, and none copies them into a cache.

## R-011-OCR-2 Models: `tessdata_fast`, not `tessdata_best`

**Decision:** `tessdata_fast` (commit `87416418657359cb625c412a48b6e1d6d41c29bd`),
`heb`, `ara`, `eng`.

| Models | heb | ara | eng | Total |
|---|---|---|---|---|
| `tessdata_fast` | 961,404 B | 1,432,056 B | 4,113,088 B | **6.5 MB** |
| `tessdata_best` | 3,704,077 B | 12,603,724 B | 15,400,601 B | 31.7 MB |

`fast` is five times smaller and, on the corpus below, reads Hebrew, Arabic and English
at 0 to 3 % character error. Its errors concentrate in mixed Hebrew/English lines
(R-011-OCR-6), where every word read with low certainty is marked for the user.
**Open:** measuring `tessdata_best` on mixed Hebrew/English lines before a public
release; it was not measured here.

## R-011-OCR-3 Licences

| Component | Version | Licence | Obligation | Met by |
|---|---|---|---|---|
| Tesseract OCR | 5.5.1 | Apache-2.0 | Licence text and notices | Licence page entry |
| Tesseract4Android | 4.9.0 | Apache-2.0 | Same | Same |
| `tessdata_fast` heb, ara, eng | `8741641` | Apache-2.0 | Same | Same |
| Leptonica | 1.85.0 | BSD-2-Clause | Copyright and licence in documentation | Licence page entry |
| libjpeg (IJG) | 9f | IJG licence | Licence text, and the statement "this software is based in part on the work of the Independent JPEG Group" | Licence page entry, statement first |
| libpng | 1.6.48 | libpng licence v2 | Licence text (no notice required for binaries, kept anyway) | Licence page entry |

All permit commercial use; none is GPL or AGPL. The texts are bundled as assets from
`third_party/tesseract/` and registered at start-up (`registerOcrLicences`); the home
screen opens the licence page. The Apache text in the AAR and in the Tesseract
repository are identical apart from whitespace.

## R-011-OCR-4 Arabic lines dropped at some text sizes

**Finding:** with the Arabic model, Tesseract sometimes returns nothing for a whole
line. At 40 px text (a typical 1080-pixel phone screenshot) the first of two Arabic
lines vanished; the same line at 30 px was read. All four page-segmentation modes tried
(3, 4, 6, 11) and a ×2 enlargement behaved the same. Which sizes fail is erratic: at
48 px it failed after scaling to 85 % and 66 %, not at 100 %, 75 % or 50 %. Hebrew and
English lines were never dropped.

| Character error by scale | 100 % | 85 % | 75 % | 66 % | 50 % |
|---|---|---|---|---|---|
| Arabic, 40 px | 54.0 % | 1.1 % | 0.0 % | 0.0 % | 0.0 % |
| Arabic, 48 px | 0.0 % | 44.8 % | 0.0 % | 51.7 % | 0.0 % |
| Arabic, dark mode | 54.0 % | 54.0 % | 2.3 % | 0.0 % | 0.0 % |
| Arabic, 1440 px wide | 0.0 % | 0.0 % | 1.1 % | 54.0 % | 0.0 % |
| Mean over 17 pictures | 8.3 % | 7.4 % | 1.4 % | 7.4 % | 2.0 % |

**Decision:** when Arabic is among the languages and the picture is at least 800 px
wide, read it a second time at 75 % and keep the reading with more letters and digits
in words read with confidence 50 or more. Every Arabic picture in the corpus is then
read in full (0 to 2.3 %). This lowers the chance of a dropped line; it is not a
guarantee, so the review screen says the text may "miss part of the message".

## R-011-OCR-5 The engine's direction marks

Tesseract puts U+200E or U+200F around every word whose direction differs from its
line's: every English word and link in a Hebrew or Arabic line. A picture cannot show
an invisible character, so these marks are always the engine's. Kept, they would sit
inside the text the user sends, and the link check reports "hidden direction
characters" in a link (`bidi_control_in_url`): a finding about the message that the
message never had. **Decision:** remove exactly U+200E and U+200F from the text and
from each word; every other invisible or direction character is kept and shown.

## R-011-OCR-6 Mixed Hebrew/English lines and wrapped links

- Hebrew one-letter prefixes joined to a Latin word are misread: `ב-Netflix` as
  `Netflix-2`, `ל-https://netflix-` as `https://netflix-7`, and `פרטי` as `1019` in the
  same line. Confidence for these is often below 75, so they are underlined and listed;
  not always (`Netflix-2` read at 86).
- Chat apps wrap long links. The picture then shows `https://parcel-` on one line and
  `pay.example/il` on the next, and OCR reads it so. **Decision:** never join. A link
  that ends a line with a character an address can break after, or whose next line
  starts with another address, raises "a link may continue on the next line … nothing
  was joined; check the whole address against the picture".

## R-011-OCR-7 Status-bar clutter

A full-screen capture's signal, Wi-Fi and battery icons were read as `יתוּתּ = ال`
(underlined as uncertain). Its two Arabic letters raised the Arabic notice on a Hebrew
screenshot. **Decision:** the notice needs at least 5 Arabic letters, the server's own
floor before Arabic can change a result (`UNSUPPORTED_ABSOLUTE_FLOOR`, with a 15 %
share, in `server/src/providers/language_scope.ts`). The server is therefore not misled
by a stray letter either.

## R-011-OCR-8 Security

- **Input:** only `content://` addresses; at most 10 MB read (the read stops past the
  limit); PNG or JPEG by the file's own signature, not its declared type; bounds read
  first, at most 50 megapixels, at least 16 px a side; decoded by Android's own decoder
  at most 4096 px on the long side. Out-of-memory is refused as "too large".
- **Parsers:** Tesseract is given pixels (`setImage(Bitmap)`), never a file, so the
  bundled Leptonica, libpng and libjpeg parsers receive no untrusted input.
- **Models:** copied from the APK to `noBackupFilesDir` through a temporary file,
  SHA-256 checked, then renamed; a model whose hash differs is never loaded.
- **Engine:** one reading at a time; a 30-second watchdog calls `stop()`; the user can
  stop; `stop` and `recycle` are serialised so a stop never touches a freed engine.
- **Release build:** R8 keeps `com.googlecode.tesseract.android.**` and
  `com.googlecode.leptonica.android.**` (JNI looks them up by name). Verified: the
  release APK reads Hebrew and Arabic on the emulator.
- **No leaks:** nothing read is logged. The release build's system log after two
  readings holds none of the recognised words; Tesseract4Android logs only its
  start-up line ("Initialized Tesseract API with language=heb+ara+eng").
- **No storage:** after reading two pictures (picker and share-in), the app's
  `cache/` is empty, `files/` holds only ART's `profileInstalled`, and `no_backup/`
  holds only the three models.

## R-011-OCR-9 Android compatibility

- minSdk 24 unchanged. Photo picker (`ACTION_PICK_IMAGES`) on API 33 and later, and on
  API 30 to 32 with SDK extension 2; the document picker (`ACTION_OPEN_DOCUMENT`, PNG
  and JPEG) before that. Neither needs a permission. The manifest gains one intent
  filter (SEND, `image/png`, `image/jpeg`) and no permission.
- `FlutterActivity` has no activity-result API, so the picker uses
  `startActivityForResult` and `onActivityResult` (deprecated but supported).
- Native libraries: arm64-v8a and x86_64 load segments are aligned to 16 KB (Android 15
  page-size requirement); armeabi-v7a is 4 KB, which 32-bit allows. The AAR's x86
  libraries are dropped by the app's ABI filters.
- Tesseract needs a file path for its models, so they are copied out of the APK once.

## R-011-OCR-10 Package size

| | arm64-v8a | armeabi-v7a | x86_64 |
|---|---|---|---|
| libtesseract.so | 4,164,360 | 3,004,948 | 4,332,136 |
| libleptonica.so | 2,878,240 | 2,160,740 | 3,104,384 |
| libjpeg.so | 251,888 | 187,096 | 281,728 |
| libpngx.so | 219,880 | 162,104 | 231,224 |
| **Native total** | **7.5 MB** | **5.5 MB** | **7.9 MB** |

Models: 6.5 MB, compressed to 3.2 MB in the APK. Licence texts: 21 KB. The universal
release APK is 83.1 MB (all three ABIs); OCR accounts for about 24 MB of it. On an
arm64 phone OCR takes about 7.5 MB of native code, 3.2 MB of compressed models in the
APK, and 6.5 MB once the models are copied out at first reading: about 17 MB. A
per-ABI or app-bundle distribution would ship only one ABI's libraries.

## R-011-OCR-11 Reading time and the default languages

Synthetic corpus (`integration_test/ocr/synthetic_screenshots.dart`, drawn on the
device; `integration_test/ocr_corpus_device_test.dart`), time to text on the emulator:

| Picture | Languages | Character error | Time | Uncertain words | Notes |
|---|---|---|---|---|---|
| Hebrew | heb+eng / all three | 0.0 % | 193 / 329 ms | 0 | |
| English | eng / all three | 0.7 % | 147 / 405 ms | 0 | link wrapped by the bubble: notice raised |
| Arabic | ara+eng / all three | 0.0 % | 251 / 371 ms | 0 | second reading kept |
| Mixed Hebrew/English | heb+eng / all three | 10.5 % | 184 / 741 ms | 2 | R-011-OCR-6 |
| Mixed Arabic/English | ara+eng / all three | 3.1 / 1.0 % | 363 / 538 ms | 0 | |
| Hebrew, dark mode | heb+eng / all three | 0.0 % | 163 / 389 ms | 0 | inverted first |
| English, dark mode | eng / all three | 0.7 % | 186 / 529 ms | 0 | inverted first |
| Hebrew, shrunk ×3 and re-enlarged | heb+eng / all three | 0.0 % | 127 / 339 ms | 0 | |
| English, shrunk ×3 and re-enlarged | eng / all three | 0.7 % | 138 / 402 ms | 0 | |
| Hebrew, small text (26 px) | heb+eng / all three | 10.3 % | 209 / 671 ms | 2 | |
| Arabic 34 px, 48 px, dark, 1440 px | ara+eng / all three | 0.0 to 2.3 % | 241 to 815 ms | 0 | R-011-OCR-4 |
| Dense full screen (2400 px, 5 bubbles) | heb+eng / all three | 3.3 % | 651 / 1,982 ms | 1 | |
| No text | all three | | | | 11 characters of status text, no message |

All three languages cost about 1.5 to 3 times the time of the two a message needs,
mainly the Arabic second reading; it never changed the result for Hebrew or English
text. **Decision:** keep all three on by default, as the owner prioritised Hebrew,
Arabic and English and a missed Arabic message is worse than a slower reading; the
screen says fewer languages read faster. On the emulator the slowest reading is 2 s,
far inside the 30-second stop. **Open:** NFR-02's 95th percentile (≤ 12 s to editable
text on 20 real images) must be measured on a physical, preferably low-end, phone.

## R-011-FR16 The shareable warning

Fixed sentences only, chosen by level and by reason **category** (credential request,
payment request, link structure, impersonation, urgency; anything else adds only the
general advice). The model's reasons, actions and limitations are never used: they can
quote the message. A unit test builds the warning for all 128 category combinations
at medium, high and unknown, in Hebrew and English, from a report whose model text is
full of a link, a phone number, an e-mail address and a name, and checks none of it
appears and every text passes the last check. Low is not offered. The share sheet is
Android's own chooser; PhishGuard excludes itself from it (it accepts shared text and
would loop the warning back into its input).

## R-011-B1 The approved AI test budget and the fallback model

- `npm run dev:real-test` (in `server/`) starts the local Worker with
  `DAILY_CEILING_CENTS:50`, `SPEND_ALERT_PERCENTS:50,80,100` and an empty
  `ALERT_WEBHOOK_URL` forced by `--var`, which overrides `server/.dev.vars` (verified
  with the stand-in: an env-file value of 7 and `--var` 8 gave an alert with
  `ceilingCents: 8`). The fallback ceiling, used if the value is missing or invalid,
  is now 50 cents too (`CEILING_FALLBACK_CENTS`).
- **The fallback model is a second provider request.** If `claude-haiku-5-5` refuses
  (`stop_reason: "refusal"`), the Worker sends the same request to
  `claude-sonnet-5-5`, billed separately. Both fall inside the 6 cents reserved before
  the first call and both count against the ceiling. No other outcome triggers it.
- With 6-cent reservations, 8 checks fit in 50 cents and the 9th is refused; settled
  spend stays just under 50 cents, so the 100 % alert seldom fires on its own and the
  `ceiling_reached` alert is the effective 100 % signal.
- No billable request was made in Feature 011.
