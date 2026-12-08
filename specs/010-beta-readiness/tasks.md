# Tasks: Feature 010, Product Integration and Beta Readiness

Status: `[x]` done and verified · `[ ]` open · **[Owner]** needs the owner.
Commits are local on `010-beta-readiness`; nothing is pushed or merged.

## Phase 1: Verify Feature 009

- [x] T1001 Feature 009 commits present, regression green, provenance recorded
      (research R1).
- [x] T1002 S10 wording: a format match never reads as proof of issuer or of a
      parcel; heading "to check with {org}". Invariant test. `69d534c`

## Phase 2: Audit

- [x] T1003 Classify every capability into the five classes (research R2).
- [x] T1004 Review the AI path: settings, validation, privacy, limits, budget
      (research R3).

## Phase 3: Real Worker locally

- [x] T1010 Fallback request settings: Sonnet 5.5 gets `tool_choice` auto and
      effort low; Haiku keeps the forced call. `2618b7c`
- [x] T1011 Loopback-only Anthropic stand-in and stand-in Worker entry, with
      config tests. `6af6950`, `3497d87`, README in this feature's last commit
- [x] T1012 Release manifest requests INTERNET (it was missing). `69f32a3`
- [x] T1013 A build without an address refuses before sending, as
      NOT_CONFIGURED. `69f32a3`
- [x] T1014 No backup or device transfer of app data; development-only cleartext,
      loopback and emulator alias only. `69f32a3`
- [x] T1015 Probes through the real Worker: report, fallback, unknown, schema,
      provider error, link check (research R3).
- [x] T1016 Device test through the real Worker in both languages:
      `integration_test/ai_check_live_worker_test.dart`, 7/7. `ccdc13f`
- [x] T1018 The documented `DISABLED` kill switch implemented and tested.
      `09bda1c`, helper fix `d6d1633`
- [x] T1019 Production entry with no key: link and summary device tests 5/5
      against `wrangler dev` on 127.0.0.1:8788.

## Phase 4: Experience

- [x] T1021 Home: the app's name as title; the dead "Saved reports" box replaced by
      "results aren't saved". `ccdc13f`
- [x] T1022 Failure screens say "not completed" once; the app bar names the
      screen. `1c0e6a7`
- [x] T1023 Hebrew and English, RTL and LTR, isolated domains, progress and
      failure states checked on device (research R4; screenshots).
- [x] T1033 The model's own words keep their own direction on the report and in
      the summary (a Hebrew answer in the English interface). `498da28`
- [x] T1034 AI answer language: decided by the owner (2026-12-08): the app's
      language. Built as T1041.

## Phase 5: Phone testing

- [x] T1017 `tool/device_test/phone_test.ps1`: checks the Worker, `adb reverse`,
      installs, opens. Run against the emulator.
- [x] T1024 Profile test APK built with `API_BASE_URL=http://127.0.0.1:8787`,
      stored outside Git with SHA-256, installed and driven on the emulator
      without a test harness: share → consent → report → summary → link run.
- [ ] T1025 **[Owner]** One pass on a physical phone (quickstart D): share from
      SMS and WhatsApp, both languages, 200 % text, TalkBack.

## Phase 6: Release security

- [x] T1020 HTTPS-only enforced by the app: a release build given `http://` had
      sent the message in plain text; now refused, re-tested on device. `b89abdf`
- [x] T1026 Release APK with both development flags: 0 FR-28/FR-30, stand-in or
      key strings; permissions and backup flags checked in the APK (research R6).
- [x] T1027 Regression: `flutter analyze` clean; `flutter test` 1,152 passed;
      server node 988 passed (3 todo), workerd 122 passed, typecheck clean.
- [x] T1035 Device journeys rerun; a pre-existing flake in the redaction journey
      (keyboard open during the confirm tap, reproduced on `b782fae`) fixed.
      `31debc0`
- [x] T1028 Server dev tooling: 7 high advisories cleared without the forced
      downgrade `npm audit` proposed. wrangler 4.171.1 plus overrides for the four
      vulnerable leaves; audit 0, all server suites pass (research R9). `d935301`
- [ ] T1029 **[Owner]** Release identity: `applicationId`, upload key and signing
      config, version policy.

## Phase 7: Hand-over

- [x] T1030 research, quickstart, plan; beta checklist updated with results and
      the owner's remaining actions.
- [ ] T1031 **[Owner]** First real AI request (quickstart R), after authorising a
      key and a ceiling.
- [x] T1032 Spend alerting: built (T1042), off by default; the owner chooses
      thresholds and webhook for the beta Worker (checklist §4).

## Phase 8: Final pre-beta engineering (owner's request, 2026-12-08)

- [x] T1041 The AI answers in the app's language, not the message's: `localeHint`
      from the app, per-language prompt for both attempts, the Worker's own
      sentences in both languages (ARB parity), policy 1.1.0. Server, app and device
      tests (research R10). `463cc45`
- [x] T1042 Privacy-preserving spend alerts, off by default: thresholds per UTC day,
      a ceiling alert, log line and optional https webhook, nothing about users; the
      ceiling and the kill switch unchanged. 17 tests, plus a workerd run through the
      stand-in Worker (research R11). `c5a2f7b`
- [x] T1043 Stand-in fix: a literal backspace byte kept it answering in Hebrew only.
      Caught on the emulator; a test now starts the stand-in. `6ea1c5f`
- [x] T1044 `server/scripts/one_real_request.mjs`: one request to 127.0.0.1 only,
      a dry run unless explicitly authorised, a fixed synthetic message, no retry.
      Tested against the stand-in (recognised as such), the keyless entry
      (NOT_CONFIGURED) and no Worker. Not run with a key.
- [x] T1045 Phone-test path re-verified. Profile APK rebuilt (SHA-256
      `48e33234…`). `phone_test.ps1` installed and opened it on the emulator. Driven
      by hand: English app with a Hebrew message gives an English answer; Hebrew app
      with an English message gives a Hebrew answer. Live tests 9/9 (stand-in) and
      5/5 (keyless production entry). Release APK with both dev flags: 0 violations.
- [x] T1046 Instructions: local key (quickstart K), one real request with costs,
      models and safeguards (R), spend-alert trial (S). FR-16 against FR-27 clarified
      (research R12). On-device OCR plan (`docs/PLAN_ON_DEVICE_OCR.md`).
- [x] T1048 The report tool carried an empty schema, so a real model would have had
      to guess the fields, and most real answers would have failed validation
      (502). It now carries the JSON Schema derived from `ModelAssessmentSchema`;
      the token allowance is 3,200 and the reservation stays 6 cents. Found while
      costing the first real request. `58792f5`
- [x] T1047 Regression: `flutter analyze` clean; `flutter test` 1,157 passed; server
      node 1,020 passed (3 todo), workerd 122 passed, typecheck clean, audit 0;
      device journeys 45/45; live AI device test 9/9 again after T1048.

## Not in Feature 010

S04 History with S06 settings (FR-13 to FR-15, FR-17), OCR (FR-03, FR-05) and the
shared summary (FR-16) are MVP Musts that are not implemented. Each needs its own
specification and none needs an outside permission. FR-16 is clarified in research
R12; OCR runs on the device (`docs/PLAN_ON_DEVICE_OCR.md`).
