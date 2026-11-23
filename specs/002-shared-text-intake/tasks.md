# Tasks: 002 — Inbound shared-text intake

**Spec:** `spec.md` · **Plan:** `plan.md` · **Traces to:** FR-23, FR-02, FR-04,
FR-11, US-01, S02

Numbered from T201 so the IDs never collide with feature 001 (T001–T117).

## Phase 1: Documentation & governance (blocking)

- [X] T201 Write the PRD amendment adding FR-23, the §12 permissions row and the §7
  clarification in `docs/PRD_AMENDMENT_001_shared_text_intake.md`
- [X] T202 Amend `.specify/memory/constitution.md` to v2.1.0 (Principle II names
  inbound share as an explicit user action; Principle VIII envelope adds FR-23)
- [X] T203 Write `specs/002-shared-text-intake/spec.md` with AC-01…AC-10 and the
  non-goals / wording constraint
- [X] T204 Write `specs/002-shared-text-intake/plan.md` with the intent-delivery
  contract and the routing rules

## Phase 2: Android platform layer

- [X] T205 Add `ACTION_SEND` (`text/plain`) and `ACTION_PROCESS_TEXT`
  (`text/plain`) intent filters to `android/app/src/main/AndroidManifest.xml`,
  with no new `<uses-permission>`
- [X] T206 Add `android/app/src/main/res/values/strings.xml` with the app label and
  the text-selection action label
- [X] T207 [P] Implement intent capture and the `phishguard/shared_text`
  MethodChannel in `MainActivity.kt`: cold-launch park + pull, warm-launch push,
  monotonic ids, consumed-intent stamp, no logging of text

## Phase 3: Flutter intake layer

- [X] T208 Add the intake model, channel interface and `MethodChannel`
  implementation in `lib/data/sharing/shared_text_channel.dart`
- [X] T209 [P] Add `lib/features/sharing/shared_text_origin.dart` for the S02
  provenance notice
- [X] T210 Implement the routing rules in
  `lib/features/sharing/shared_text_listener.dart` (dedupe, blank-ignore, cancel,
  reset, load text, `go('/input')`)
- [X] T211 Mount the listener in `lib/app.dart`, passing the live router
- [X] T212 Add the Hebrew-first provenance notice (`inputFromSharedAppNotice`) to
  `lib/l10n/app_he.arb` and `lib/l10n/app_en.arb`, and render it on S02; clear the
  origin when the user continues to consent

## Phase 4: Tests

- [X] T213 [P] Unit tests for payload decoding and dedupe in
  `test/unit/shared_text_channel_test.dart`
- [X] T214 Widget tests for AC-01…AC-10 in
  `test/widget/shared_text_intake_test.dart`, including proof that
  `FakeAnalysisApi` records no request before the confirm tap and that an in-flight
  attempt for the old text is cancelled rather than reported

## Phase 5: Device verification

- [X] T215 Verify real `ACTION_SEND` and `ACTION_PROCESS_TEXT` intents (cold and
  warm) against the installed debug build on the Pixel_8 AVD, and record the
  result in `plan.md` §Verification
- [X] T216 Inspect the Google Messages per-message action menu on the AVD and
  record, in `spec.md` §"Known limitation", whether a share action for an
  individual SMS exists; if it does not, keep copy/paste documented as the SMS path

## Deliberately NOT in this feature

- [ ] ~~Automatic SMS detection~~ — blocked by Google Play policy; see
  `spec.md` §Background. Requires a Play exception the app cannot yet qualify for.
- [ ] ~~Notification-listener intake~~ — no Play exception exists.
- [ ] ~~On-device pre-filter~~ — only meaningful with automatic detection, which is
  blocked.

## Still open from feature 001 (unchanged by this work)

T074 (ajv), T077 (miniflare burst), T089 (deployed Worker), T103 (live-key eval),
T116 (Durable Object runtime tests).
