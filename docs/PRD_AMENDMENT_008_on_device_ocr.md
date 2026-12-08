# PRD Amendment 008: on-device screenshot OCR (FR-03, FR-05) and the shareable warning (FR-16)

**Status:** **approved by the project owner, 2026-12-08** (owner instruction quoted in
§F). Implemented in Feature 011 (`specs/011-screenshot-ocr-share-warning/`).
**Date:** 2026-12-08
**Amends:** `docs/PhishGuard_AI_PRD.pdf` v1.0: §8 (FR-03, FR-04, FR-05, FR-16), §9
(US-02), §11 (drops the planned `POST /v1/ocr` interface), NFR-02 (languages) and open
question Q-01 (OCR provider), which this amendment closes.

> The PRD is a PDF that cannot be edited here. This file is the normative text and
> governs for the sections it names until the PRD is consolidated.

## A. What changes

| | PRD v1.0 | As amended |
|---|---|---|
| Where OCR runs | On the server (`POST /v1/ocr`, provider to be chosen, Q-01) | **On the phone.** The picture is never transmitted. `/v1/ocr` is dropped and Q-01 is closed |
| Consent for OCR (FR-04, US-02) | A first confirmation uploads the image for OCR; a second one starts the analysis | **No upload, so no OCR consent.** The text read from the picture goes through the existing, unchanged consent step before any analysis upload |
| Languages read (FR-05, NFR-02) | Hebrew and English | **Hebrew, Arabic and English**, in that priority. The AI analysis still examines Hebrew and English only (Constitution V); the screen says so whenever the text holds Arabic |
| FR-16 shareable warning | Specified, not built | **Built**, as fixed text through the Android share sheet (§C) |

FR-03 (PNG or JPEG of up to 10 MB, a preview, refusal of an unsupported or damaged
file with an explanation) and the NFR-02 time limits (a 30-second stop per attempt)
are unchanged.

## B. Rules for screenshot OCR (normative)

1. **On the phone only.** The picture, and any part of it, is never sent anywhere. The
   recognition code makes no network request.
2. **Nothing persisted.** The picture lives in memory while the check is open and is
   dropped when the user leaves it, chooses another picture, or clears the text. It is
   never written to a file, a cache, history (FR-13) or a log. Image metadata is not
   read. The bundled language models are the only files the feature writes; they are
   copied once into the app's no-backup storage and checked by SHA-256 before use.
3. **No new Android permission.** Pictures come from the system photo picker (no
   permission), the document picker on older Android versions, or a picture another
   app shares (the sender grants read access to that one picture).
4. **Choosing is not reading.** Reading starts only from the user's tap.
5. **Never verified, never corrected.** The text is shown as read automatically and
   possibly wrong. The app changes only whitespace at line ends, runs of blank lines,
   and the engine's own invisible direction marks (U+200E, U+200F), which a picture
   cannot contain. Every visible character, and so every letter of a link, stays as
   read. Words read with low certainty are marked (not by colour alone). Links are
   listed exactly as read, cannot be tapped, and are never joined, completed or
   corrected; a link that may continue on the next line is pointed out. A hard-to-read
   picture, and text in Arabic, are each called out.
6. **Review, then edit, then the normal consent.** The user compares the text with the
   picture, edits it in the ordinary input screen, and only the existing consent step
   can send the text, never the picture. The consent step says the picture is not
   sent.
7. **Failures are explained:** too large, unsupported, damaged, unreadable, no text
   found, reading stopped after 30 seconds, engine unavailable. Each offers another
   picture or typing the message.

## C. Rules for FR-16, the shareable warning (normative)

1. Built **only from fixed sentences** of the app's own translations, chosen by the
   report's risk level and by its reasons' categories. The original message, its
   links, names, numbers and the model's own wording are never included.
2. The level is **attributed to the automated AI assessment**, which is called an
   assessment, not a verdict, that can be wrong (Principle IV). An `unknown` level
   says no level could be determined. A `low` level is **not offered**: a "warning"
   saying "low risk" would travel as reassurance.
3. Before sharing, the user sees **the exact text**. Sharing opens the Android share
   sheet; the user picks the app and the person; nothing is preselected and nothing
   is sent by the app itself.
4. A last check refuses any text with a digit, `@`, a link or address-like token, or
   an invisible or direction control character.

## D. Third-party components

Tesseract OCR 5.5.1, Tesseract4Android 4.9.0 and the `tessdata_fast` models (Apache-2.0),
Leptonica 1.85.0 (BSD-2-Clause), libjpeg 9f (IJG licence) and libpng 1.6.48 (libpng
licence). All allow commercial use. Their notices are bundled and shown on the app's
licence page, with the acknowledgement libjpeg's licence requires. Versions, sources and
SHA-256 values: `third_party/tesseract/README.md`. No GPL or AGPL component.

## E. AI test budget (recorded with this amendment)

For the first real AI tests the owner approved a daily ceiling of 50 US cents
(`DAILY_CEILING_CENTS=50`, also the server's fallback when the value is missing) and
spending alerts at 50 %, 80 % and 100 % with no external webhook. No billable request
is made until the owner authorises it.

## F. Owner instruction (2026-12-08)

> "I approve the following engineering decisions:
> - Amend the PRD to move OCR from server-side processing to on-device processing.
> - Prioritize Hebrew, Arabic and English OCR.
> - Keep screenshot processing local, with no external image transmission.
> - Implement FR-16, the shareable scam warning.
> - Prepare initial AI testing with DAILY_CEILING_CENTS=50.
> - Configure spending alert thresholds at 50%, 80% and 100%, with external webhooks
>   disabled. …
> Handle mixed Hebrew, Arabic and English text, low-quality screenshots and
> recognition failures. Never silently alter suspicious URLs or present uncertain OCR
> output as verified text. Avoid persistent screenshot storage and unnecessary Android
> permissions. Implement FR-16 through the native Android share sheet using fixed,
> privacy-preserving warning text. Do not include original messages, personal details
> or suspicious URLs. Clearly attribute any risk level to the AI assessment. …
> Do not initiate billable requests until I explicitly authorize them. … Keep all
> previous production and privacy gates intact."

## G. Not changed

- FR-02 (AI analysis), FR-24 (link check), FR-27, FR-29: unchanged in behaviour.
- FR-25 (G2b, G3b, G7 to G9), FR-26 (G-006-2 to G-006-5), FR-28 (G-008-R) and FR-30
  (G-009-R, G-009-V) stay as they were; their gates are untouched.
- No server endpoint is added. The analysis request carries only the text the user
  confirmed.
