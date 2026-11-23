# Feature Specification: 002 — Inbound shared-text intake

**Traces to:** FR-23 (new, PRD Amendment 001), FR-02, FR-04, FR-11, US-01, S02
**Constitution:** v2.1.0 — Principles I, II, V, VII, VIII, IX
**Status:** approved for implementation (owner, 2026-11-23), Phase 1 of the
"Instant SMS protection" pillar
**Branch note:** this work was implemented on `001-text-paste-analysis` because the
working tree held an unrelated uncommitted change at the time; it belongs on
`002-shared-text-intake` when committed (Constitution, Branching).

---

## Background: why this, and not automatic SMS detection

Automatic SMS phishing detection was researched before this spec was written. The
findings that shaped it:

1. **Android permits it; Google Play does not.** A non-default app *can* receive
   `SMS_RECEIVED_ACTION` — the platform docs call it "a non-abortable broadcast…
   intended for apps that—while not selected as the default SMS app—need to read
   special incoming messages". But Play's "Use of SMS or Call Log permission
   groups" policy restricts those permissions to the user's default SMS/Phone/
   Assistant handler, plus a closed list of reviewed exceptions.
2. **The exception that fits is circular.** The "Anti-SMS phishing ('smishing')"
   exception exists but "requires a track record of significant protection for
   users" evidenced by analyst reports, benchmarks and publications. The
   "Caller ID, spam detection and/or spam blocking" exception states no track
   record, but every exception is additionally gated on there being "no
   alternative method to provide the core functionality" — and this feature *is*
   that alternative method.
3. **SMS permissions are hard-restricted.** Since Android 10 they must be
   allowlisted by the installer; users cannot grant them manually.
4. **The OTP APIs cannot do it.** SMS User Consent only surfaces a message
   containing "a 4-10 character alphanumeric string with at least one number",
   within five minutes of starting a listener, one message per consent. SMS
   Retriever only delivers messages carrying the app's own hash.
5. **Notification and accessibility routes are policy dead ends.** Play's
   sensitive-permissions policy has no notification-listener exception table at
   all, and lists "SMS or phone notification enhancement and alerts" among
   invalid uses for non-default apps; the Accessibility API is "prohibited from
   being used to bypass Android security and privacy controls".

Conclusion: the realistic, policy-clean, permission-free form of "instant" is to
make PhishGuard a **destination** for text the user chooses to send it.

---

## User scenarios

### Primary (US-01, extended)

A Hebrew-speaking user has a suspicious message open in some app. They select or
share its text to PhishGuard. The text appears in the editable input field. They
review it, remove anything they do not want to send, confirm the upload, and get a
report. Nothing was transmitted until they confirmed.

### Acceptance criteria

| ID | Given | When | Then |
|---|---|---|---|
| AC-01 | Text in another app | the user shares it to PhishGuard (cold start) | the app opens on S02 with the text in the field; **no analysis request is made** |
| AC-02 | PhishGuard already running on any screen | a share arrives | the app navigates to S02 with the new text; no analysis request is made |
| AC-03 | A shared text is on S02 | the user shares a *different* text | the new text replaces it; any earlier consent is irrelevant because none is pending and consent is minted per tap from the field's live value |
| AC-04 | The consent step is open for text A | a share of text B arrives | the consent step is left for S02 holding B; **a confirmation for A can never upload B** |
| AC-05 | An analysis of text A is in flight | a share of text B arrives | the in-flight attempt is cancelled (FR-11), no report is shown for it, and S02 holds B; the only text ever uploaded is A |
| AC-06 | A share has been handled | the identical intent is delivered again | it is ignored; the field and the route do not change |
| AC-07 | Any state | a share whose text is empty or whitespace-only arrives | it is ignored entirely; an existing draft is preserved |
| AC-08 | Text selected in another app | the user picks PhishGuard from the text-selection menu | same as AC-01/AC-02, and the source app's text is **never modified** |
| AC-09 | A shared text is in the field | the user looks at S02 | a notice states the text came from another app and must be reviewed before sending |
| AC-10 | Any shared text | at any point before the confirm tap | `AnalysisApi` has recorded zero requests |

---

## Functional requirements

- **FR-23.1** The app MUST declare an `ACTION_SEND` + `text/plain` intent filter so
  it appears as a share destination in apps that share text.
- **FR-23.2** The app MUST declare an `ACTION_PROCESS_TEXT` + `text/plain` intent
  filter so it appears in the text-selection action menu where the OEM/app
  supports it.
- **FR-23.3** Received text MUST be routed to S02 (`/input`) and placed in the
  editable field. It MUST NOT be routed to the consent step, to the report, or to
  any code path that transmits.
- **FR-23.4** Cold launch (app not running) and warm launch (app running, any
  screen) MUST both be handled.
- **FR-23.5** A duplicate delivery of an already-handled intake MUST be ignored.
- **FR-23.6** An intake arriving during the consent step or during an in-flight
  analysis MUST invalidate the current flow as described in AC-04/AC-05. **A
  consent decision for one text MUST NEVER authorize a different text.**
- **FR-23.7** Blank intake MUST be ignored without disturbing existing state.
- **FR-23.8** The shared text MUST NOT be logged, persisted, or transmitted
  without the existing explicit confirmation (FR-04, NFR-06, NFR-07).
- **FR-23.9** Over-length intake (> 5000 chars, `data-model.md: PastedMessage.text`)
  MUST surface the existing FR-02 error and MUST NOT be submittable. It MUST NOT be
  silently truncated.

## Non-goals, and a wording constraint

Out of scope and explicitly **not** built:

- reading SMS/MMS/RCS, the message database, notifications, or the clipboard;
- any background service, receiver, or scheduled work;
- any new permission (`RECEIVE_SMS`, `READ_SMS`,
  `BIND_NOTIFICATION_LISTENER_SERVICE`, accessibility — none requested);
- automatic detection, alerting, or scoring of messages not shared to the app;
- becoming the default SMS handler.

**Wording constraint (Constitution II, IV):** no surface — UI copy, store listing,
README, report, or presentation — may describe this as automatic or real-time SMS
protection. The honest description is "one-gesture checking of a message you
choose".

## Known limitation: Google Messages has no per-message Share

**Verified, not assumed.** On the Pixel_8 AVD, Android 17 (API 37), with Google
Messages `messages.android_20261106_00_RC04` (6 Nov 2026 build), long-pressing a
received SMS offers exactly six actions:

> **Forward · Copy · Star · Delete · Select more · Info**

There is no Share action, so **PhishGuard cannot appear in that menu at all** —
no intent filter can change this, because Messages never issues an
`ACTION_SEND`. `Forward` targets a conversation, not an app. Text selection
inside the bubble is not offered either, so `ACTION_PROCESS_TEXT` is not
reachable there.

### Consequence: copy/paste is the SMS path, and must be documented as such

The verified SMS workflow is **long-press → Copy → open PhishGuard → paste**,
which was walked end to end on the device: the copied SMS reached the input
field through the keyboard's clipboard suggestion, the counter read 61/5000 and
the consent gate behaved exactly as for typed text.

`ACTION_SEND` intake is therefore **not** an SMS feature. It is a feature for
every app that *does* share text — email clients, browsers, WhatsApp, Telegram,
notes, document viewers — where it does work, as the share-sheet verification in
`plan.md` shows.

**Nothing in this app, its store listing, or its documentation may describe
PhishGuard as protecting SMS automatically, or imply that checking an SMS is a
one-tap operation.** For SMS it is: copy, switch app, paste, confirm.
