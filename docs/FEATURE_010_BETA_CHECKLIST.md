# Feature 010: what a usable beta needs

**Prepared:** 2026-12-08, after Feature 009. **Status:** checklist for the owner, not
an authorisation. Nothing here is approved: every step marked **[Owner]** needs the
owner's explicit, recorded decision before work starts.

A "usable beta" here means a small, closed group of testers. They install a signed
build on their own Android phones. In Hebrew and in English they can check a message
(AI, FR-02), check a link (FR-24), share text into the app (FR-23) and read "What the
checks found" (FR-27), with the checks answered by a deployed server.

## 1. Where the app stands

| Capability | Built | What a beta still needs |
|---|---|---|
| FR-23 share into the app · FR-29 language | Yes, in release builds | Physical-device pass |
| FR-02 AI message check | Yes; device-tested only against a stub | A deployed server, provider key, spend ceiling |
| FR-24 structural link check | Yes; device-tested only against a stub | A deployed server |
| FR-27 "What the checks found" | Yes | Real FR-02 and FR-24 answers |
| FR-25 threat-list hostname check | Partial; local staging only | Gates G2b, G3b, G7 to G9: **leave out** |
| FR-26 documented scam patterns | Engine only, hidden; no admitted rule | G-006-2 to G-006-5: **leave out** |
| FR-28 community reports | Development builds only | G-008-R (§D of Amendment 006): **leave out** |
| FR-30 reference numbers | Development builds only; no verifier | G-009-R for the on-device part; G-009-V per organisation for any check: **leave out, or record G-009-R** |

The server (`server/`, `phishguard-proxy`) has a Workers runtime, install and IP rate
limiters and a cost-ceiling object. It calls Anthropic with `ANTHROPIC_API_KEY`. It
has never been deployed.

## 2. Owner decisions (blocking)

- [ ] **[Owner]** Authorise a closed beta: the number of testers, who they are, and
      for how long.
- [ ] **[Owner]** Choose the distribution channel. Google Play internal testing
      needs a developer account, which costs a one-time fee. Sideloading a signed APK
      costs nothing but has no update channel. No paid service is authorised today.
- [ ] **[Owner]** Authorise deploying the server to a **beta** environment (not
      production), and decide on hosting and its cost.
- [ ] **[Owner]** Authorise a paid AI provider key, a monthly spend ceiling and
      per-install limits. FR-02 cannot work without them.
- [ ] **[Owner]** Fix the beta scope. Recommended: FR-02, FR-23, FR-24, FR-27 and
      FR-29, with FR-25, FR-26, FR-28 and FR-30 left out.
- [ ] **[Owner]** Have a privacy review of what the beta transmits. That is the
      message text the user confirms (FR-02, via the server to the AI provider) and
      the links (FR-24). Under Israeli privacy law, it needs a tester-facing privacy
      notice and a stated retention period (none is intended).

## 3. App engineering

- [ ] Replace `applicationId "com.example.phishguard"`, which stores reject, and the
      Kotlin package that goes with it.
- [ ] Release signing: the release build is signed with the **debug key** today
      (`android/app/build.gradle.kts`, `signingConfig = debug`). Create an upload
      key and keep the keystore and passwords out of the repository.
- [ ] Set a version policy (`versionName`, `versionCode`) and a changelog for each
      beta drop.
- [ ] Build the beta with `--dart-define=API_BASE_URL=<beta server>`. Add a check
      that fails the build when it is empty (`Env.requireApiBaseUrl`).
- [ ] Rerun the release-build check (strings in `libapp.so`): no FR-28 or FR-30
      routes, keys or destinations, and FR-26 still unwired.
- [ ] App icon, name, and store or sideload text in Hebrew and English, plus a
      privacy-notice link inside the app.
- [ ] Feedback: crash or usage telemetry would breach NFR-07 as written. Decide
      between none (testers report by hand) and an opt-in channel, which would need
      an amendment.

## 4. Server engineering

- [ ] Deploy `phishguard-proxy` to the beta environment. Set `ANTHROPIC_API_KEY`
      as a secret, never in a file. Set the rate limits and the cost ceiling the
      owner chose.
- [ ] Confirm, on the deployed server, that no message text or link reaches the
      logs (NFR-07). Confirm that nothing is stored after a response.
- [ ] Run the live device tests (`integration_test/*_live_worker_test.dart`)
      against the beta URL, on the emulator and on a phone.
- [ ] Set an alert, or a hard stop, when the cost ceiling is reached. Check what
      the app shows when the ceiling refuses a check, in both languages.
- [ ] Write a rollback plan: switch the server off, and the app keeps working
      on the device (FR-23, FR-29) with honest "not available" states.

## 5. Quality before testers

- [ ] Do one full pass on at least one physical phone (none so far; T652 is still
      blocked). Cover cold start, sharing from SMS and WhatsApp, both languages,
      200 % text and TalkBack.
- [ ] Check timing on that phone: AI and link checks over mobile data, plus the
      on-device steps.
- [ ] Rerun the regression: `flutter analyze`, `flutter test` (1,137 tests at
      Feature 009), the device journeys, and the server's `vitest` suite.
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
