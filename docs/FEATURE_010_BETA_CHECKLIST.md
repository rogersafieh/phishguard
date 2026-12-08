# Feature 010: what a usable beta needs

**Prepared:** 2026-12-08, after Feature 009. **Updated:** 2026-12-08, after the
Feature 010 engineering work and the final pre-beta changes (`specs/010-beta-readiness/`). **Status:** checklist for
the owner, not an authorisation. Nothing here is approved: every step marked
**[Owner]** needs the owner's explicit, recorded decision before work starts.

A "usable beta" here means a small, closed group of testers. They install a signed
build on their own Android phones. In Hebrew and in English they can check a message
(AI, FR-02), check a link (FR-24), share text into the app (FR-23) and read "What the
checks found" (FR-27), with the checks answered by a deployed server.

## 1. Where the app stands

| Capability | Built | What a beta still needs |
|---|---|---|
| FR-23 share into the app · FR-29 language | Yes, in release builds; share-in driven on the emulator from the installed test APK | Physical-device pass |
| FR-03/FR-05 screenshot OCR (on the phone) · FR-16 shareable warning | Yes, in release builds (Feature 011); OCR, the photo picker, a picture shared from the Files app and the Android share sheet driven on the emulator | Physical-device pass, including a low-end phone for reading time |
| FR-02 AI message check | Yes. Tested end to end through the **real** Worker on the emulator, with only Anthropic replaced by a local stand-in (9/9, both languages). The answer is in the app's language, whatever the message's language | A key, a ceiling, one real request, a deployment |
| FR-24 structural link check | Yes. Tested against the real production Worker entry with no key (5/5) | A deployment |
| FR-27 "What the checks found" | Yes; both sections done through the real Worker | Real FR-02 and FR-24 answers |
| FR-25 threat-list hostname check | Partial; local staging only | Gates G2b, G3b, G7 to G9: **leave out** |
| FR-26 documented scam patterns | Engine only, hidden; no admitted rule | G-006-2 to G-006-5: **leave out** |
| FR-28 community reports | Development builds only | G-008-R (§D of Amendment 006): **leave out** |
| FR-30 reference numbers | Development builds only; no verifier | G-009-R for the on-device part; G-009-V per organisation for any check: **leave out, or record G-009-R** |

The server (`server/`, `phishguard-proxy`) has a Workers runtime, install and IP rate
limiters, a cost-ceiling object and, since Feature 010, a working kill switch
(`DISABLED`). It calls Anthropic with `ANTHROPIC_API_KEY`. It has never been deployed
and has never made a real Anthropic request.

## 2. Owner decisions (blocking)

- [ ] **[Owner]** Authorise a closed beta: the number of testers, who they are, and
      for how long.
- [ ] **[Owner]** Choose the distribution channel. Google Play internal testing
      needs a developer account, which costs a one-time fee. Sideloading a signed APK
      costs nothing but has no update channel. No paid service is authorised today.
- [ ] **[Owner]** Authorise deploying the server to a **beta** environment (not
      production), and decide on hosting and its cost.
- [ ] **[Owner]** Authorise a paid AI provider key, a daily spend ceiling and
      per-install limits. FR-02 cannot work without them.
- [ ] **[Owner]** Fix the beta scope. Recommended: FR-02, FR-23, FR-24, FR-27 and
      FR-29, with FR-25, FR-26, FR-28 and FR-30 left out.
- [ ] **[Owner]** Have a privacy review of what the beta transmits. That is the
      message text the user confirms (FR-02, via the server to the AI provider) and
      the links (FR-24). Under Israeli privacy law, it needs a tester-facing privacy
      notice and a stated retention period (none is intended).
- [x] AI answer language: decided by the owner (2026-12-08). The AI answers in the
      language chosen in the app, whatever the message's language. Built, policy
      1.1.0 (`463cc45`). The first real request confirms that the model follows it.
- [x] Spend alerting: built, off by default (`c5a2f7b`). The hard ceiling and the
      kill switch are unchanged. The thresholds and the webhook are owner settings
      (§4).

## 3. App engineering

- [ ] **[Owner]** Replace `applicationId "com.example.phishguard"`, which stores
      reject, and the Kotlin package that goes with it.
- [ ] **[Owner]** Release signing: the release build is signed with the **debug
      key** today (`android/app/build.gradle.kts`, `signingConfig = debug`). Create
      an upload key and keep the keystore and passwords out of the repository.
- [ ] Set a version policy (`versionName`, `versionCode`) and a changelog for each
      beta drop.
- [x] Release builds can reach the server: the release manifest now requests
      INTERNET (it did not, so a release build could not make either check).
- [x] HTTPS only, enforced by the app: a release build given an `http://` address
      had sent the message in plain text; it now refuses anything but `https://`
      and says "not configured". A build with no address says the same and sends
      nothing.
- [x] No cloud backup or device transfer of app data.
- [x] Release-build check rerun on an APK built with both development flags: no
      FR-28 or FR-30 routes, keys or destinations; no stand-in material; no key.
- [ ] Build the beta with `--dart-define=API_BASE_URL=<beta https URL>`.
- [ ] App icon, name, and store or sideload text in Hebrew and English, plus a
      privacy-notice link inside the app.
- [ ] Feedback: crash or usage telemetry would breach NFR-07 as written. Decide
      between none (testers report by hand) and an opt-in channel, which would need
      an amendment.

## 4. Server engineering

- [ ] **[Owner]** For local tests only: a key in `server/.dev.vars`, with a Console
      workspace spend limit (quickstart K). For the beta Worker:
      `npx wrangler secret put ANTHROPIC_API_KEY`, never in a tracked file. Set `DAILY_CEILING_CENTS` (for example `300` = $3.00 a
      day) and `IP_LIMIT_PER_HOUR` (60). Leave `DISABLED` unset; `true` switches the
      AI check off at once, with the link check still working. Set a spend limit in
      the Anthropic Console as a second ceiling.
- [ ] **[Owner]** One real request first (`specs/010-beta-readiness/quickstart.md`,
      step R, `server/scripts/one_real_request.mjs`). It sends nothing without an
      explicit flag. It costs about 0.035 to 0.06 cent, and at most 2.8 cents for its
      message; 6 cents is reserved. It confirms that Anthropic accepts the request as
      sent and answers in the requested language. The local stand-in enforces the
      documented rules but cannot prove that.
- [ ] **[Owner]** Spend alerts for the beta Worker: choose `SPEND_ALERT_PERCENTS`
      (for example `50,80`) and, if wanted, a webhook
      (`npx wrangler secret put ALERT_WEBHOOK_URL`, https only). Leaving them unset
      keeps alerts off.
- [x] The server's local dev tooling upgraded (wrangler 4.171.1, targeted overrides
      for four vulnerable leaves, no forced downgrade): `npm audit` 0 (was 7 high),
      all server tests pass (`d935301`).
- [ ] Deploy `phishguard-proxy` to the beta environment (`npx wrangler deploy`;
      `workers.dev` only, no routes).
- [ ] Confirm, on the deployed server, that no message text or link reaches the
      logs (NFR-07). Locally, the server logs request id, duration and status only.
- [ ] Run the live device tests (`integration_test/*_live_worker_test.dart`)
      against the beta URL, on the emulator and on a phone.
- [x] Rollback without a redeploy: `DISABLED=true` stops all AI spend; the app
      then says the check was not performed and keeps working on the device.
- [x] Refusal fallback fixed: Claude Sonnet 5.5 rejects a forced tool choice, so
      every refusal by the primary model had become a provider error.

## 5. Quality before testers

- [ ] **[Owner]** One full pass on at least one physical phone (T652, T1025). Ready:
      `tool/device_test/phone_test.ps1` and the test APK in
      `%LOCALAPPDATA%\phishguard-builds\011-screenshot-ocr-share-warning\` (SHA-256
      beside it). Cover cold start, sharing from SMS and WhatsApp, both languages,
      200 % text and TalkBack, and since Feature 011 a screenshot from the gallery and
      from WhatsApp, its reading time, and sharing a warning.
- [ ] Check timing on that phone: AI and link checks over mobile data, plus the
      on-device steps.
- [x] Regression rerun after the final pre-beta changes: `flutter analyze` clean,
      `flutter test` 1,157 passed, server 1,020 node + 122 workerd tests passed,
      `npm audit` 0, device journeys 45/45, live Worker tests 9/9 and 5/5. The
      phone-test APK was rebuilt and installed with `phone_test.ps1`.
- [ ] Wording review in Hebrew by a native reader of every state the beta shows,
      especially "not completed", "unknown" and the limits of the AI.

## 6. Gates that stay closed

A beta does not open these. Each needs its own recorded owner decision:

- **G-008-R** (FR-28): privacy, security and legal reviews, a moderation plan, a
  hosting decision, and approval of real collection.
- **G-009-R** (FR-30, on-device part): the owner opens both official addresses by
  hand and re-checks them by 2027-03-08. Also a manual S10 re-check, a wording review,
  a TalkBack pass and approval.
- **G-009-V** (any reference check against an organisation): written authorisation
  or a published API, terms of use, data handling, rate limits and owner approval,
  separately for each organisation. Nothing in the app contacts anyone today.
- **FR-25** G2b, G3b, G7 to G9 · **FR-26** G-006-2 to G-006-5 and admitted rules.

## 7. Exit criteria for the beta

- [ ] Testers complete an AI check and a link check on their own phones, in their
      own language, without help.
- [ ] No tester reads any screen as "this message is safe" (Principle IV). Ask
      directly.
- [ ] No message text found in server logs; spend within the ceiling.
- [ ] Every issue found is recorded, then fixed or deferred by the owner.

## 8. Not in the beta, still MVP "Musts"

S04 History with S06 privacy settings (FR-13 to FR-15, FR-17: encrypted local
reports, 30-day retention) is not implemented. The home screen says plainly that
results are not saved. It needs no outside permission.

**Done in Feature 011 (2026-12-08):** screenshot OCR (FR-03, FR-05), on the phone,
in Hebrew, Arabic and English (PRD Amendment 008), and the shareable warning (FR-16).
Both are in release builds; both still need the physical-device pass in §1.

- **FR-16** shares a reduced warning built from fixed sentences only (the level,
  attributed to the AI assessment; advice by reason category; a disclaimer; no
  source text, identifying details or addresses) through the Android share sheet,
  after a preview. FR-27 remains the in-app evidence view.
- **OCR:** on the device with Tesseract 5.5.1 (Hebrew, Arabic and English models,
  Apache-2.0). The screenshot never leaves the phone and is never stored. Record:
  `specs/011-screenshot-ocr-share-warning/research.md`.
