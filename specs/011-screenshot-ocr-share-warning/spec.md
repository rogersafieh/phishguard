# Feature 011: Screenshot OCR on the phone and the shareable warning

**Branch:** `011-screenshot-ocr-share-warning` · **Date:** 2026-12-08 ·
**Authority:** PRD Amendment 008 (owner approval, 2026-12-08) ·
**Requirements:** FR-03, FR-04, FR-05, FR-16, US-02, US-05, NFR-02

## Scope

A user can check a screenshot of a suspicious message, not only pasted text: pick a
picture or share one into PhishGuard, have its text read **on the phone**, compare and
correct the text, and send it through the existing analysis flow with its usual
consent. After a report, the user can share a fixed, privacy-preserving warning with
others through the Android share sheet.

Out of scope: cropping, several pictures at once, reading text from a camera, iOS,
history (FR-13), and any server change other than the approved test budget recorded
in Amendment 008 §E.

## User scenarios

### US1: Check a screenshot (P1)

A user receives a suspicious message as a picture, or prefers to screenshot it.

1. Home → "Check a screenshot" → the screen says the picture stays on the phone and
   is not saved → "Choose a picture" opens the system photo picker (no permission).
2. The chosen picture is shown. Nothing is read until "Read the text".
3. The text appears for review: marked as read automatically and possibly wrong or
   incomplete, words read with low certainty underlined (with a legend), links listed
   exactly as read and not tappable, and a note when a link may continue on the next
   line, when the picture was hard to read, or when the text holds Arabic.
4. "Edit the text and continue" opens the ordinary input screen with the text, a note
   that it came from a picture, and a way to compare with the picture.
5. The ordinary consent step says the picture is not sent. Only after the user
   confirms is the text (never the picture) sent for analysis.

**Acceptance:** nothing is transmitted before the consent step's confirmation; the
analysed text is exactly the text the user confirmed; the picture is never written to
storage.

### US2: Share a picture into PhishGuard (P1)

From a gallery, files or chat app: Share → PhishGuard AI. The app opens the screenshot
check with that picture chosen and unread. A picture that cannot be used (too large,
not PNG or JPEG, damaged, unreadable) is refused with the reason and a way on.

### US3: Pictures that read badly (P1)

Dark mode, shrunk and re-shared pictures, small text, mixed Hebrew, Arabic and English
lines, pictures without text, and reading that takes too long are each handled: the
user is told what happened and can retry, choose another picture or type the message.
Uncertain output is never presented as verified, and links are never silently altered.

### US4: Share a warning (P2, FR-16)

After a report at medium, high or unknown level, "Share a warning (without your
message)" shows the exact text, then opens the Android share sheet. The text holds the
AI assessment's level, attributed to the AI and called fallible, advice chosen by the
report's reason categories, and a footer; never the message, a link, a name or a
number. A low level offers no warning.

## Requirements

- **R1** Reading runs on the phone, with no network request and no image transmission.
- **R2** No picture is persisted; no new Android permission is requested.
- **R3** PNG and JPEG only, up to 10 MB and 50 megapixels; only `content://` addresses
  are read; the type is checked from the file's own signature.
- **R4** Hebrew, Arabic and English models are bundled, checked by SHA-256 before use;
  the user chooses which languages to read (all three by default, at least one).
- **R5** One reading stops after 30 seconds (NFR-02) and can be stopped by the user.
- **R6** Only whitespace and the engine's invisible direction marks are changed in
  the text; links are shown as read; uncertain words and possibly wrapped links are
  pointed out.
- **R7** The read text reaches analysis only through S02 and the existing consent step.
- **R8** The AI check's language scope is stated whenever the text holds Arabic.
- **R9** FR-16 text is built from fixed sentences only and passes a last check (no
  digit, `@`, link-like token or control character) before it is offered.
- **R10** The components' licences appear on the app's licence page.

## Success criteria

- **SC1** On a synthetic corpus (Hebrew, Arabic, English, mixed lines, dark mode,
  shrunk pictures, small text, a dense full screen), every reading completes, with a
  character error rate under 25 % and well under the 30-second limit.
- **SC2** Device journeys: picker, share-in, reading, review, editing, consent and the
  real share sheet, on the emulator, in debug and release builds.
- **SC3** The release APK passes the content scan and gains no permission.

## Assumptions

- `tessdata_fast` is accurate enough for review-then-edit use; its errors are shown,
  not hidden (research R-011-OCR-2).
- The physical-device pass, including a low-end phone for reading time, is the
  owner's (beta checklist §1).
