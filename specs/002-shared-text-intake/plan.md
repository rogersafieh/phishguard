# Implementation Plan: 002 — Inbound shared-text intake

**Spec:** `specs/002-shared-text-intake/spec.md`
**Constitution check:** Principles I (FR-23 traceability), II (user-initiated, one
consent gate, no new permission), V (Hebrew-first notice), VII (layered, tested),
VIII (envelope extended by amendment), IX (verified on a device).

## Constitution Check

| Principle | How this plan complies |
|---|---|
| I | Every new file maps to a task in `tasks.md` and to FR-23. |
| II | No permission added. Intake lands in the editable field; the only transmit call site remains `ConsentStep._confirmUpload`. Consent is still minted per tap from the live field value, so it cannot cover a different text. |
| III | No new network surface, no new key, no clickable link introduced. |
| IV | No risk level is produced or shown by this feature. |
| V | The provenance notice is authored in `app_he.arb` first, mirrored in `app_en.arb`. |
| VI | Nothing is persisted; the text lives only in `InputController`, as before. |
| VII | Platform boundary behind an interface so the routing logic is widget-testable with no emulator. |
| IX | Verified against real intents on the Pixel_8 AVD; results recorded below. |

## Architecture

```
Android MainActivity  ──MethodChannel──>  SharedTextChannel (data/)
  ACTION_SEND                                   │
  ACTION_PROCESS_TEXT                           ▼
                                        SharedTextListener (features/sharing)
                                                │
                            ┌───────────────────┼────────────────────┐
                            ▼                   ▼                    ▼
                    AnalysisService      InputController      GoRouter.go('/input')
                    .cancel()/.reset()   .onTextChanged()
```

### The intent-delivery contract

Channel `phishguard/shared_text`.

| Direction | Method | Payload |
|---|---|---|
| Dart → native | `takePendingSharedText` | — → `{id:int, text:String, source:String}` or `null` |
| native → Dart | `onSharedText` | `{id:int, text:String, source:String}` |

`source` ∈ `share` (`ACTION_SEND`) \| `processText` (`ACTION_PROCESS_TEXT`).

**Why both directions.** A cold launch delivers the intent to
`configureFlutterEngine`, before Dart has registered a handler, so native parks it
and Dart *pulls* it once on startup. A warm launch (`onNewIntent`) happens while
Dart is alive, so native *pushes* it. Both paths carry a monotonic `id` and Dart
ignores an `id` it has already handled, so a push and a pull that race deliver the
share exactly once (FR-23.5).

**Why the intent is flagged consumed.** `Activity.getIntent()` keeps returning the
launch intent, so any recreation that re-runs `configureFlutterEngine` would
re-deliver the same share. Native stamps a private boolean extra on the intent
after capture and skips an intent already carrying it. (After a full process death
and restore the stamp may not survive; re-delivering then is correct, because the
field contents were lost with the process.)

**Why `PROCESS_TEXT` returns no result.** The caller passes
`EXTRA_PROCESS_TEXT_READONLY`; a handler may return edited text. PhishGuard never
sets a result, so the source app keeps its text byte-for-byte (AC-08). This is
deliberate: a phishing-check tool must never rewrite the user's message.

### Routing rules (`SharedTextListener`)

In order, on every accepted intake:

1. `id <= lastHandledId` → ignore (FR-23.5).
2. `text.trim().isEmpty` → ignore completely; do not navigate, do not clear the
   draft (FR-23.7).
3. `AnalysisService.cancel()` — a no-op unless an attempt is pending; aborts the
   HTTP call so no report lands for superseded text (AC-05, FR-11).
4. `AnalysisService.reset()` — clears a terminal attempt so the report screen
   cannot be re-entered showing the previous text's verdict.
5. `InputController.onTextChanged(text)` — the session text becomes the new text.
6. `SharedTextOrigin.set(source)` — drives the S02 provenance notice (AC-09).
7. `router.go('/input')` — `go`, not `push`: it **resets** the stack, so no
   consent step or report survives underneath holding the old text (AC-04). This
   is the same reasoning as `leaveFlow` in `report_controller.dart`.

Steps 3–7 are synchronous within one event, so no frame can observe a state where
the field holds the new text while a consent screen for the old one is still live.

### Consent safety argument (FR-23.6)

A `ConsentDecision` is minted inside `_confirmUpload` from `_textController.text`
at the instant of the tap, is bound by value, and is single-use. There is no
long-lived "pending consent" object for an intake to invalidate. The only way a
decision could cover the wrong text would be for the consent screen to survive an
intake and then be tapped — which rule 7 prevents by resetting the stack, and
which the `AnalysisService` single-flight check would catch regardless.

## Files

| File | Change |
|---|---|
| `android/app/src/main/AndroidManifest.xml` | two intent filters; filter label |
| `android/app/src/main/res/values/strings.xml` | **new** — app + share-target labels |
| `android/app/src/main/kotlin/.../MainActivity.kt` | intent capture + channel |
| `lib/data/sharing/shared_text_channel.dart` | **new** — intake model + channel interface + impl |
| `lib/features/sharing/shared_text_listener.dart` | **new** — routing rules |
| `lib/features/sharing/shared_text_origin.dart` | **new** — provenance for the S02 notice |
| `lib/app.dart` | mount the listener; pass the router |
| `lib/features/input/input_screen.dart` | provenance notice; clear origin on continue |
| `lib/l10n/app_he.arb`, `app_en.arb` | `inputFromSharedAppNotice` |
| `test/unit/shared_text_channel_test.dart` | **new** |
| `test/widget/shared_text_intake_test.dart` | **new** |

## Testing strategy

- **Unit** — payload decoding: a malformed or partial map must yield `null`
  rather than throwing on the platform boundary.
- **Widget** — all ten acceptance criteria, driven through a fake channel with the
  real router and the real `AnalysisService`; `FakeAnalysisApi.sentBodies` proves
  AC-10 (nothing uploaded) and AC-05 (only the old text was ever sent).
- **Device** — real `ACTION_SEND` and `ACTION_PROCESS_TEXT` intents delivered by
  `adb shell am start` to the installed debug build, cold and warm, plus the
  existing `integration_test` suite for regression.
- **Not tested automatically** — whether a given third-party app offers a share
  action. That is the source app's behaviour; it is inspected manually and
  recorded below.

## Verification

Device: **Pixel_8 AVD, Android 17 (API 37)**, `sdk_gphone64_x86_64`,
debug build installed from `build/app/outputs/flutter-apk/app-debug.apk`,
2026-11-23.

### Registration

| Check | Command | Result |
|---|---|---|
| Share target registered | `cmd package query-activities -a android.intent.action.SEND -t text/plain` | `com.example.phishguard.MainActivity` listed |
| Text-selection action registered | `cmd package query-activities -a android.intent.action.PROCESS_TEXT -t text/plain` | `com.example.phishguard.MainActivity` listed |
| No new permissions | `dumpsys package com.example.phishguard` | requested: `INTERNET`, `ACCESS_NETWORK_STATE`, `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`. **No SMS, notification or accessibility permission.** |

The packaged manifest
(`build/app/intermediates/packaged_manifests/debug/.../AndroidManifest.xml`)
confirms the same three. `dumpsys` additionally lists `ACCESS_LOCAL_NETWORK`,
which is **not** in the app's manifest — it is added by the platform on
Android 17 for apps that hold `INTERNET` and target below API 37. Worth
re-checking before a release build, but it is not something this feature
introduced.

### Behaviour

| Case | Method | Result |
|---|---|---|
| AC-01 cold launch | `am force-stop`, then `am start -a …SEND --es …TEXT '<Hebrew>'` | App opened on S02 with the Hebrew text, 47/5000 counter, RTL correct |
| AC-02 warm launch | second `am start …SEND` into the running app | `am` reported "intent has been delivered to currently running top-most instance" (i.e. `onNewIntent`); field replaced, 52/5000 |
| AC-08 text selection | `am start -a …PROCESS_TEXT --es …PROCESS_TEXT '<Hebrew>' --ez …READONLY true` | Same S02 landing; no result returned to the caller |
| Share sheet | `am start -a …SEND` with no component | System "Share" sheet listed **PhishGuard AI** first; tapping it opened S02 with the text |
| AC-09 provenance | all of the above | Hebrew notice "הטקסט הגיע לכאן משיתוף מיישום אחר…" shown with the share icon |
| AC-09 negative | paste the same text by hand | No provenance notice |
| AC-10 | every case above | S02 reached, never the consent step or a request |

### Not verified on the device

- The consumed-intent stamp against a real activity recreation. The routing
  rules declare `orientation|screenSize|…` in `configChanges`, so Flutter
  handles those without recreation, and no other recreation path was reachable
  by `adb`. The dedupe logic itself is covered by AC-06 in
  `test/widget/shared_text_intake_test.dart`.
- Behaviour after process death, where the stamp may not survive the intent's
  re-parcelling. Re-delivering then is the intended outcome: the field contents
  were lost with the process.
